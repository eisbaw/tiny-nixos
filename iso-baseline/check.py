"""Boot the ISO from a CD-ROM drive and verify the autologin root shell on the serial console."""
import argparse
import os
import selectors
import subprocess
import sys
import time
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("iso", type=Path)
parser.add_argument("--kernel", required=True, help="expected uname -r")
parser.add_argument("--toplevel", required=True, help="expected /run/current-system target")
parser.add_argument("--memory", type=int, default=1024, help="guest RAM in MiB")
parser.add_argument("--timeout", type=int, default=600, help="seconds until the probe must pass")
options = parser.parse_args()
qemu = os.environ.get("QEMU", "qemu-system-x86_64")
# TCG like every other check: the build sandbox has no /dev/kvm. The ISO is the only drive;
# -boot d makes SeaBIOS boot its El Torito (isolinux) record.
args = [
    qemu, "-machine", "accel=tcg", "-cpu", "max", "-smp", "2",
    "-m", str(options.memory), "-display", "none", "-serial", "stdio",
    "-monitor", "none", "-nic", "none", "-no-reboot",
    "-cdrom", str(options.iso), "-boot", "d",
]
# The ISO's stage 1 mounts the CD (iso9660) at /iso and its squashfs store at /nix/.ro-store.
# is-system-running --wait blocks until boot finished, so "running" also means no failed unit;
# --failed is listed anyway so a failure names the unit in the log. systemctl is not on PATH:
# the gist forces environment.systemPackages to a filtered corePackages, which drops the
# systemd package NixOS normally adds, so call it through the booted system's systemd link.
probe = (
    "systemctl=/run/current-system/systemd/bin/systemctl && "
    "test \"$(id -u)\" = 0 && test \"$(cat /proc/1/comm)\" = systemd && "
    ". /etc/os-release && test \"$ID $VERSION_ID\" = 'nixos 26.05' && "
    f"test \"$(uname -r)\" = {options.kernel} && "
    f"test \"$(readlink /run/current-system)\" = {options.toplevel} && "
    "test \"$(findmnt -n -o FSTYPE /iso)\" = iso9660 && "
    "test \"$(findmnt -n -o FSTYPE /nix/.ro-store)\" = squashfs && "
    "echo \"version: $(uname -sr) $PRETTY_NAME\" && "
    "$systemctl list-units --failed --no-legend --no-pager && "
    "test -z \"$($systemctl list-units --failed --no-legend --no-pager)\" && "
    "test \"$($systemctl is-system-running --wait)\" = running && "
    "printf 'VERIFIED_%d\\n' $((63001+71))\n"
)
with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                      stderr=subprocess.STDOUT) as vm:
    try:
        log = bytearray()
        sent = False
        start = time.monotonic()
        with selectors.DefaultSelector() as selector:
            selector.register(vm.stdout, selectors.EVENT_READ)
            while time.monotonic() - start < options.timeout:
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
                if b"VERIFIED_63072" in log:
                    break
    finally:
        vm.terminate()
if b"VERIFIED_63072" not in log:
    sys.exit("Boot probe did not pass" if sent else "No root shell on the serial console")
print(f"\n=== iso-baseline: OK ({time.monotonic() - start:.0f} s)", flush=True)
