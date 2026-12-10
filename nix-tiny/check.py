"""Boot the disk, validate stage 2, log out, check respawn, then power down."""
import argparse, os, selectors, subprocess, sys, time
p = argparse.ArgumentParser()
p.add_argument("disk")
p.add_argument("--memory", default="64")
p.add_argument("--initramfs-only", action="store_true")
a = p.parse_args()
args = [os.environ.get("QEMU","qemu-system-x86_64"), "-machine","accel=tcg","-cpu","max","-m",a.memory,"-display","none","-monitor","none","-serial","stdio","-nic","none","-no-reboot","-drive",f"file={a.disk},format=raw,if=virtio,readonly=on"]
checks = """
test "$(id -u)" = 0 &&
test "$(readlink /proc/1/exe)" = /bin/busybox &&
test "$(tr '\\000' ' ' </proc/1/cmdline)" = '/bin/busybox init ' &&
test -x /run/current-system/activate &&
test "$(readlink /run/current-system)" = "$(readlink /run/booted-system)" &&
test -L /usr/bin/env && test -L /bin/sh &&
. /etc/os-release && test "$ID $VERSION_ID" = 'nixos 26.05' &&
grep -q ' /nix/store squashfs ro,' /proc/mounts &&
echo $$ >/run/first-shell && printf 'PASS_%d\\n' 1
""".strip().replace("\n"," ")
if a.initramfs_only:
    checks = checks[:checks.index('test -x /run/current-system')] + 'test -d /nix/store && ' + checks[checks.index('echo $$ >'):]
steps = [(b"appliance# ",checks), (b"PASS_1\r\nappliance# ","exit"),
         (b"exit\r\nappliance# ",'test "$$" != "$(cat /run/first-shell)" && printf \'PASS_%d\\n\' 2'),
         (b"PASS_2\r\n","poweroff")]
with subprocess.Popen(args,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT) as vm:
    try:
        log = b""
        with selectors.DefaultSelector() as sel:
            sel.register(vm.stdout,selectors.EVENT_READ)
            deadline = time.monotonic()+45
            while time.monotonic()<deadline:
                if not sel.select(0.5):
                    continue
                chunk=os.read(vm.stdout.fileno(),65536)
                if not chunk: break
                sys.stdout.buffer.write(chunk)
                sys.stdout.flush()
                log += chunk
                if steps and steps[0][0] in log:
                    needle,cmd=steps.pop(0)
                    log=log.split(needle,1)[1]
                    # Discard earlier prompt output before the respawn command.
                    if cmd=="exit": log=b""
                    vm.stdin.write((cmd+"\n").encode())
                    vm.stdin.flush()
        try:
            vm.wait(timeout=10)  # the serial stream closes when QEMU exits; let it be reaped
        except subprocess.TimeoutExpired:
            pass
        if steps or vm.poll() is None and b"Power down" not in log:
            raise SystemExit("boot probe incomplete")
        if vm.wait(timeout=5): raise SystemExit("QEMU failed")
    finally:
        if vm.poll() is None: vm.kill()
