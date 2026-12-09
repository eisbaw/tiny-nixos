"""Boot an appliance disk and verify an interactive local login."""
import argparse
import os
import selectors
import subprocess
import sys
import time
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("image", type=Path)
parser.add_argument("--memory", type=int, default=128, help="guest RAM in MiB")
options = parser.parse_args()
qemu = os.environ.get("QEMU", "qemu-system-x86_64")
args = [
    qemu, "-machine", "accel=tcg", "-cpu", "max", "-smp", "2",
    "-m", str(options.memory), "-display", "none", "-serial", "stdio",
    "-monitor", "none", "-nic", "none", "-no-reboot",
    "-drive", f"file={options.image},format=raw,if=virtio,readonly=on",
]
probe = (
    "test \"$(id -u)\" = 0 && test \"$(cat /proc/1/comm)\" = systemd && "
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
    "printf 'VERIFIED_%d\\n' $((63001+71))\n"
)
with subprocess.Popen(args, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                      stderr=subprocess.STDOUT) as vm:
    try:
        log = bytearray()
        sent = False
        deadline = time.monotonic() + 240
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
                if b"VERIFIED_63072" in log:
                    break
    finally:
        vm.terminate()
if b"VERIFIED_63072" not in log:
    sys.exit("Boot probe did not pass")
