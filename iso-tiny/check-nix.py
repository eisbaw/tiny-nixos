"""Boot the ISO, wait for a root shell, run /run/nix-probe and expect DAEMON_OK_42."""
import argparse, os, selectors, subprocess, sys, time
p = argparse.ArgumentParser()
p.add_argument("iso")
p.add_argument("--memory", default="128")
p.add_argument("--prompt", default="appliance# ", help="root shell prompt to wait for")
p.add_argument("--boot", choices=["cdrom", "disk"], default="cdrom", help="see check.py")
a = p.parse_args()
media = ["-cdrom", a.iso, "-boot", "d"] if a.boot == "cdrom" else ["-drive", f"file={a.iso},format=raw,if=virtio,readonly=on"]
args = [os.environ.get("QEMU", "qemu-system-x86_64"), "-machine", "accel=tcg", "-cpu", "max", "-smp", "2",
        "-m", a.memory, "-display", "none", "-monitor", "none", "-serial", "stdio", "-nic", "none",
        "-no-reboot", *media]
with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as vm:
    try:
        log, sent = b"", False
        deadline = time.monotonic() + 400
        with selectors.DefaultSelector() as sel:
            sel.register(vm.stdout, selectors.EVENT_READ)
            while time.monotonic() < deadline and b"DAEMON_OK_42\r\n" not in log:
                if not sel.select(0.5):
                    continue
                chunk = os.read(vm.stdout.fileno(), 65536)
                if not chunk:
                    break
                sys.stdout.buffer.write(chunk)
                sys.stdout.flush()
                log += chunk
                if not sent and a.prompt.encode() in log:
                    vm.stdin.write(b"sh /run/nix-probe\n")
                    vm.stdin.flush()
                    sent = True
    finally:
        vm.kill()
if b"DAEMON_OK_42\r\n" not in log:
    sys.exit("nix-daemon probe did not pass")
