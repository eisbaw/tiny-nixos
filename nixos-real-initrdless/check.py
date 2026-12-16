"""Boot the writable disk three times: switch to generation 2, reboot into it, roll back, reboot.

Every guest command is checked; a failing one prints CHECKFAIL and the script exits non-zero.
"""
import argparse
import os
import re
import selectors
import subprocess
import sys
import time

p = argparse.ArgumentParser()
p.add_argument("disk", help="writable copy of the NixOS disk image")
p.add_argument("cache", help="ext4 image holding the generation-2 binary cache and nix-demo.nix")
p.add_argument("--gen1", required=True)
p.add_argument("--gen2", required=True)
p.add_argument("--memory", default="1024")
p.add_argument("--online", action="store_true", help="also install the pinned channel, run nix-shell -p, rebuild and reboot")
a = p.parse_args()
if a.online:
    # Validation scratch only, never release size: the guest's local nixos-rebuild
    # builds the intentionally-uncached toolchain packages with ALL their outputs
    # (man/debug included), and composefs's randomized store-fill test needs the rest.
    # Growth is reported separately from the installed system (see README).
    os.truncate(a.disk, os.stat(a.disk).st_size + 8 * 1024**3)
PROMPT = re.compile(rb"root@nixos:~\]#")


# Run at the end of every boot. udev resolves rule programs without PATH lookups only if no
# rule needs one (services.udev.path is reduced): it logs any program it could not run.
# console.enable is off (headless contract): there must be no vconsole setup or kbd, but the
# getty module (backported to not depend on console.enable) must still run the serial
# autologin getty this script logs in through, plus the VT getty.
HEALTH = [
    "! journalctl -b -u systemd-udevd --no-pager | grep -E 'Failed to execute|No such file or directory'",
    "systemctl is-active serial-getty@ttyS0.service getty@tty1.service",
    "systemctl cat serial-getty@ttyS0.service | grep -q -- '--autologin root'",
    "! systemctl cat systemd-vconsole-setup.service && test ! -e /etc/vconsole.conf && test ! -e /etc/kbd",
    "! nix-store -qR /run/current-system | grep -E -- '-kbd-'",
]


def boot(name, commands, timeout=900):
    commands = commands + HEALTH
    qemu = os.environ.get("QEMU", "qemu-system-x86_64")
    accel = "kvm:tcg" if os.access("/dev/kvm", os.W_OK) else "tcg"
    args = [qemu, "-machine", f"accel={accel}", "-cpu", "max", "-smp", "2", "-m", a.memory,
            "-display", "none", "-monitor", "none", "-serial", "stdio",
            "-nic", "user,model=virtio-net-pci" if a.online else "none",
            "-drive", f"file={a.disk},format=raw,if=virtio",
            "-drive", f"file={a.cache},format=raw,if=virtio,readonly=on"]
    print(f"=== boot {name} ({accel})", flush=True)
    # Written to a file first, so no guest command can read the rest of the script from the tty.
    script = "cat >/tmp/check.sh <<'EOF'\n"
    script += "".join(f"{c} || echo CHECKFAIL {i}\n" for i, c in enumerate(commands))
    script += "echo __CHECK__END__\nEOF\nsh /tmp/check.sh </dev/null; sync; poweroff\n"
    log, sent, start = b"", False, time.monotonic()
    with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as vm:
        with selectors.DefaultSelector() as sel:
            sel.register(vm.stdout, selectors.EVENT_READ)
            while time.monotonic() - start < timeout:
                if not sel.select(0.5):
                    if vm.poll() is not None:
                        break
                    continue
                chunk = os.read(vm.stdout.fileno(), 65536)
                if not chunk:
                    break
                sys.stdout.buffer.write(chunk)
                sys.stdout.flush()
                log += chunk
                if not sent and PROMPT.search(log):
                    vm.stdin.write(script.encode())
                    vm.stdin.flush()
                    sent = True
            if vm.poll() is None:
                vm.kill()
    out = log.split(b"__CHECK__END__")
    if not sent or len(out) < 3:  # the echoed command line and its output
        sys.exit(f"boot {name}: guest did not finish the script")
    failed = sorted({int(n) for n in re.findall(rb"^CHECKFAIL (\d+)", log.replace(b"\r", b""), re.M)})
    if failed:
        sys.exit(f"boot {name}: failed: " + "; ".join(commands[i] for i in failed))
    print(f"=== boot {name}: OK ({time.monotonic() - start:.0f} s)", flush=True)


def su(password):
    """nobody runs the su wrapper on a pseudo-terminal, typing password, to become authprobe.

    script(1) ends the session when its input ends, so type only after su has prompted and
    keep the input open until su is done (bounded: su then exits and script with it).
    """
    return (f"(sleep 2; echo {password}; sleep 6) | su -s /bin/sh nobody -c "
            f"\"script -qec '/run/wrappers/bin/su authprobe -c whoami' /dev/null\"")


def su_ok(password):
    return f"out=$({su(password)}) && echo \"$out\" | tr -d '\\r' | grep -q 'authprobe$'"


g1, g2 = a.gen1, a.gen2
current = 'test "$(readlink /run/current-system)" = '
booted = 'test "$(readlink /run/booted-system)" = '
boot("1: generation 1, switch to generation 2", [
    current + g1,
    'test "$(systemctl is-system-running --wait)" = running',
    "nix-store --verify --check-contents",
    "test -f /etc/nixos/configuration.nix && test -f /etc/nixos/kernel.config",
    # Booted without an initramfs: the kernel mounted the root named on its command line, and
    # stage 2's activation mounted the mutable /etc overlay. An /etc edit must survive reboots.
    "grep -qw 'root=/dev/vda1' /proc/cmdline && test ! -e /run/booted-system/initrd",
    "! grep -q INITRD /boot/extlinux/extlinux.conf",
    'test "$(findmnt -n -o FSTYPE /etc)" = overlay && findmnt -n -o OPTIONS /etc | grep -q upperdir=/.rw-etc/upper',
    "echo persisted > /etc/initrdless-probe",
    "df -B1 / && du -s -B1 /nix/store /boot",
    # ip loads libbpf and libelf at startup: the BPF/libelf client works without debuginfod.
    "ip -V | grep -q libbpf && ip link show lo",
    # The terminfo database and its runtime readers (tput, clear) work for the serial
    # console's TERM and the common fallbacks; the musl candidate has no tic/infocmp.
    "(for t in vt220 linux xterm-256color; do tput -T $t cols >/dev/null && clear -T $t >/dev/null || exit 1; done)",
    # Name-service lookups (as used by the daemon for nixbld users) work from files.
    "getent passwd root nobody nixbld1 >/dev/null && getent group nixbld >/dev/null",
    # Password authentication through PAM, crypt and the setuid su/passwd wrappers, as an
    # unprivileged caller (root's su never asks). Correct passwords must pass, wrong ones must
    # fail, and passwd must refuse a wrong current password. su insists on a terminal, so
    # script(1) gives it one. The probe user is removed again.
    "useradd -m -s /bin/sh authprobe && echo authprobe:Correct-Pw-1 | chpasswd",
    "grep -q '^authprobe:[$]' /etc/shadow",
    su_ok("Correct-Pw-1"),
    "! " + su("Wrong-Pw"),
    "! printf 'Wrong-Pw\\nNew-Pw-22x\\nNew-Pw-22x\\n' | su -s /bin/sh authprobe -c /run/wrappers/bin/passwd",
    "printf 'Correct-Pw-1\\nNew-Pw-22x\\nNew-Pw-22x\\n' | su -s /bin/sh authprobe -c /run/wrappers/bin/passwd",
    "! " + su("Correct-Pw-1"),
    su_ok("New-Pw-22x"),
    "userdel -r authprobe && ! getent passwd authprobe",
    "mkdir -p /mnt && mount -o ro /dev/vdb /mnt",
    'out=$(su -s /bin/sh nobody -c "HOME=/tmp nix-build --no-out-link /mnt/nix-demo.nix") && test "$(cat $out)" = sandboxed',
    f"nix-store -r {g2} --option substituters file:///mnt --option require-sigs false",
    '''NIX_BUILD_SHELL=/run/current-system/sw/bin/bash nix-shell /mnt/shell-probe.nix --pure --run 'test "$shellMarker" = from-nix-shell && "$hello/bin/hello"' ''',
    f"nixos-rebuild switch --no-reexec --store-path {g2}",
    current + g2,
    "hello | grep -q 'Hello, world!'",
    "test $(ls -d /nix/var/nix/profiles/system-*-link | wc -l) = 2",
    f"grep -q {g1} /boot/extlinux/extlinux.conf && grep -q {g2} /boot/extlinux/extlinux.conf",
    "nixos-rebuild list-generations",
    "df -B1 /",
])
boot("2: generation 2 after reboot, roll back", [
    current + g2,
    "test -f /etc/nixos/configuration.nix",
    'test "$(cat /etc/initrdless-probe)" = persisted && test -f /.rw-etc/upper/initrdless-probe',
    "! grep -q INITRD /boot/extlinux/extlinux.conf",
    # shutdownRamfs is off: every prior poweroff must have left ext4 clean, so this
    # boot may not replay a journal or clean up orphans.
    "! dmesg | grep -E 'EXT4-fs.*(recovery|orphan)'",
    "df -B1 / && du -s -B1 /nix/store /boot",
    booted + g2,
    "hello | grep -q 'Hello, world!'",
    "nixos-rebuild switch --no-reexec --rollback",
    current + g1,
    "test ! -e /run/current-system/sw/bin/hello",
])
boot("3: generation 1 after reboot", [
    current + g1,
    booted + g1,
    "! dmesg | grep -E 'EXT4-fs.*(recovery|orphan)'",
    'test "$(cat /etc/initrdless-probe)" = persisted && rm /etc/initrdless-probe',
    "nix-store --verify --check-contents",
])
if a.online:
    boot("4: nix-shell and rebuild from the pinned channel", [
        "echo ',+' | sfdisk --no-reread --no-tell-kernel -N 1 /dev/vda && partx -u /dev/vda && resize2fs /dev/vda1",
        "df -B1 /",
        # dhcpcd runs in the background, so the prompt can precede the route and DNS. Wait
        # (bounded, 90 s) until both work; the assertion after the loop still fails if not.
        "for i in $(seq 90); do ip -4 route show default | grep -q . && getent hosts releases.nixos.org >/dev/null && break; sleep 1; done; "
        "ip -4 route show default | grep -q . && getent hosts releases.nixos.org",
        "nix-channel --add https://releases.nixos.org/nixos/26.05/nixos-26.05.15577.02c2b5b48355 nixos",
        "nix-channel --update",
        "nix-shell -p hello --run hello",
        '''nix-shell -p hello --run 'echo "int main(void) { return 0; }" > /tmp/shell-probe.c; "$CC" /tmp/shell-probe.c -o /tmp/shell-probe && /tmp/shell-probe' ''',
        "cfg=/etc/nixos/configuration.nix; grep -q networking.hostName $cfg || cfg=/etc/nixos/base-configuration.nix; "
        "sed -i 's/networking.hostName = \"nixos\";/environment.systemPackages = [ pkgs.hello ]; networking.hostName = \"nixos\";/' $cfg",
        "nixos-rebuild switch",
        'test "$(readlink /run/current-system)" != ' + g1,
        "hello | grep -q 'Hello, world!'",
        "nixos-rebuild list-generations",
        "df -B1 /",
    ], timeout=3000)
    boot("5: reboot into the locally built generation", [
        'test "$(readlink /run/booted-system)" = "$(readlink /run/current-system)"',
        'test "$(readlink /run/current-system)" != ' + g1,
        "! dmesg | grep -E 'EXT4-fs.*(recovery|orphan)'",
        "! grep -q INITRD /boot/extlinux/extlinux.conf && test ! -e /run/booted-system/initrd",
        "hello | grep -q 'Hello, world!'",
        "nix-store --verify --check-contents",
    ])
print("NIXOS_REAL_OK")
