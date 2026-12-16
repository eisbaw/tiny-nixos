"""Boot the ISO from a CD-ROM drive and verify an interactive local login on the serial console.

iso-slim's probe (appended layout) with the store mounted as an overlay over the squashfs."""
import argparse
import os
import selectors
import subprocess
import sys
import time
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("iso", type=Path)
# 256, not systemd-slim's 128: from the CD, 128 MiB boots but crawls (minutes per unit, getty's
# /dev/ttyS0 wait times out). 256 and 512 both pass in about 2 minutes under TCG.
parser.add_argument("--memory", type=int, default=256, help="guest RAM in MiB")
parser.add_argument("--timeout", type=int, default=600, help="seconds until the probe must pass")
options = parser.parse_args()
qemu = os.environ.get("QEMU", "qemu-system-x86_64")
# As iso-baseline: TCG (no /dev/kvm in the sandbox), the ISO is the only drive, and -boot d
# makes SeaBIOS boot its El Torito (isolinux) record.
args = [
    qemu, "-machine", "accel=tcg", "-cpu", "max", "-smp", "2",
    "-m", str(options.memory), "-display", "none", "-serial", "stdio",
    "-monitor", "none", "-nic", "none", "-no-reboot",
    "-cdrom", str(options.iso), "-boot", "d",
]
probe = (
    "{ test \"$(id -u)\" = 0 && test \"$(cat /proc/1/comm)\" = systemd && "
    ". /etc/os-release && test \"$ID $VERSION_ID\" = 'nixos 26.05' && "
    "test \"$(uname -r)\" = 6.18.66 && ls /run/current-system >/dev/null && "
    "systemctl is-active --quiet multi-user.target && "
    "test \"$(systemctl is-system-running --wait)\" = running && "
    "echo session=$XDG_SESSION_ID && test -n \"$XDG_SESSION_ID\" && "
    "getent passwd root && getent hosts localhost && "
    "nss=/nix/store/c07lnqjmlanqigp5g007i561n0gmb95l-systemd-260.5/lib && "
    "LD_BIND_NOW=1 LD_LIBRARY_PATH=$nss getent -s myhostname hosts localhost && "
    "LD_BIND_NOW=1 LD_LIBRARY_PATH=$nss getent -s systemd passwd root && "
    "test \"$(/bin/busybox id -u)\" = 0 && "
    # Booted from the CD: no virtio disk exists, the squashfs on loop0 (backed by the raw CD at
    # partition 2's offset) is the overlay's lower layer, and the store is the overlay.
    "test -b /dev/sr0 && test ! -e /dev/vda && "
    "/bin/busybox grep -q '^/dev/loop0 /nix/.ro-store squashfs ' /proc/mounts && "
    "/bin/busybox grep -q '^overlay /nix/store overlay ' /proc/mounts && "
    "test \"$(cat /sys/block/loop0/loop/backing_file)\" = /dev/sr0 && "
    "echo \"store: $(cat /sys/block/loop0/loop/backing_file) offset $(cat /sys/block/loop0/loop/offset)\" && "
    # is-system-running=running already implies no failed unit; listing them names the culprit.
    "systemctl list-units --failed --no-legend --no-pager && "
    "test -z \"$(systemctl list-units --failed --no-legend --no-pager)\" && "
    "printf 'VERIFIED_%d\\n' $((63001+71)); } || { "
    # On failure, name the culprit and end now instead of at the timeout.
    "SYSTEMD_COLORS=0 systemctl list-units --failed --no-pager; "
    "SYSTEMD_COLORS=0 journalctl -b --no-pager -p warning | tail -40; "
    "printf 'PROBE_FAILED_%d\\n' $((1+1)); }\n"
)
with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                      stderr=subprocess.STDOUT) as vm:
    try:
        log = bytearray()
        sent = False
        start = time.monotonic()
        deadline = start + options.timeout
        with selectors.DefaultSelector() as selector:
            selector.register(vm.stdout, selectors.EVENT_READ)
            while time.monotonic() < deadline:
                if not selector.select(1):
                    continue
                chunk = os.read(vm.stdout.fileno(), 65536)
                if not chunk:
                    break
                sys.stdout.buffer.write(chunk)
                sys.stdout.buffer.flush()
                log.extend(chunk)
                if not sent and b"root@nixos:~]#" in log:
                    vm.stdin.write(probe.encode())
                    vm.stdin.flush()
                    sent = True
                if b"VERIFIED_63072" in log or b"PROBE_FAILED_2" in log:
                    break
    finally:
        vm.terminate()
if b"VERIFIED_63072" not in log:
    sys.exit("Boot probe did not pass" if sent else "No root shell on the serial console")
print(f"\n=== iso-nix base probe: OK ({time.monotonic() - start:.0f} s)", flush=True)
