"""Boot the ISO, validate stage 2, log out, check respawn, then power down."""
import argparse, os, selectors, subprocess, sys, time
p = argparse.ArgumentParser()
p.add_argument("iso")
p.add_argument("--memory", default="128")
p.add_argument("--layout", choices=["initrd", "squashfs"], required=True)
# cdrom: the ISO as an IDE CD-ROM and SeaBIOS boots its El Torito record (-boot d).
# disk: the same file as a virtio disk; SeaBIOS boots the isohybrid MBR.
p.add_argument("--boot", choices=["cdrom", "disk"], default="cdrom")
a = p.parse_args()
media = ["-cdrom", a.iso, "-boot", "d"] if a.boot == "cdrom" else ["-drive", f"file={a.iso},format=raw,if=virtio,readonly=on"]
args = [os.environ.get("QEMU","qemu-system-x86_64"),"-machine","accel=tcg","-cpu","max","-m",a.memory,"-display","none","-monitor","none","-serial","stdio","-nic","none","-no-reboot",*media]
# Where the store must come from: the initramfs copy (no block-device filesystem mounted at all),
# or the squashfs file on the ISO9660 volume of the boot medium.
if a.layout == "initrd":
    store = "test -d /nix/store && ! grep -q -e squashfs -e iso9660 /proc/mounts"
else:
    device = "/dev/sr0" if a.boot == "cdrom" else "/dev/vda"
    store = f"grep -q '^{device} /iso iso9660 ro,' /proc/mounts && grep -q ' /nix/.ro-store squashfs ro,' /proc/mounts"
checks = f"""
test "$(id -u)" = 0 &&
test "$(readlink /proc/1/exe)" = /bin/busybox &&
test "$(tr '\\000' ' ' </proc/1/cmdline)" = '/bin/busybox init ' &&
{store} &&
echo $$ >/run/first-shell && printf 'PASS_%d\\n' 1
""".strip().replace("\n"," ")
steps = [(b"appliance# ",checks), (b"PASS_1\r\nappliance# ","exit"),
         (b"exit\r\nappliance# ",'test "$$" != "$(cat /run/first-shell)" && printf \'PASS_%d\\n\' 2'),
         (b"PASS_2\r\n","poweroff")]
with subprocess.Popen(args,stdin=subprocess.PIPE,stdout=subprocess.PIPE,stderr=subprocess.STDOUT) as vm:
    try:
        log = b""
        with selectors.DefaultSelector() as sel:
            sel.register(vm.stdout,selectors.EVENT_READ)
            deadline = time.monotonic()+90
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
