"""Boot the ISO from -cdrom, wait for the root shell, run /run/nix-probe and expect DAEMON_OK_42."""
import argparse, os, selectors, subprocess, sys, time
from pathlib import Path

p = argparse.ArgumentParser()
p.add_argument("iso", type=Path)
p.add_argument("--memory", type=int, default=256, help="guest RAM in MiB")
# The base probe takes about 2 minutes to a shell under TCG from the CD; sandboxed builds,
# two full --check-contents passes and GC add to it.
p.add_argument("--timeout", type=int, default=900, help="seconds until the probe must pass")
p.add_argument("--prompt", default="root@nixos:~]#", help="root shell prompt to wait for")
a = p.parse_args()
args = [os.environ.get("QEMU", "qemu-system-x86_64"), "-machine", "accel=tcg", "-cpu", "max", "-smp", "2",
        "-m", str(a.memory), "-display", "none", "-monitor", "none", "-serial", "stdio", "-nic", "none",
        "-no-reboot", "-cdrom", str(a.iso), "-boot", "d"]
start = time.monotonic()
with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as vm:
    try:
        log, sent = b"", False
        deadline = start + a.timeout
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
                    # A failing probe prints a marker, so the check ends promptly instead of at the timeout.
                    vm.stdin.write((b"sh /run/nix-probe || { SYSTEMD_COLORS=0 journalctl -b --no-pager -u nix-daemon | tail -40; "
                                  b"echo NIX_PROBE_FAILED; }\n"))
                    vm.stdin.flush()
                    sent = True
                if b"NIX_PROBE_FAILED\r\n" in log:
                    break
    finally:
        vm.kill()
if b"DAEMON_OK_42\r\n" not in log:
    sys.exit("nix-daemon probe did not pass" if sent else "No root shell on the serial console")
print(f"\n=== iso-nix nix-daemon probe: OK ({time.monotonic() - start:.0f} s)", flush=True)
