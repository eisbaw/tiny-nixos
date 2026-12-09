"""Boot the disk, run the guest Nix probe, and verify shutdown."""
import argparse, os, selectors, subprocess, sys, time
p = argparse.ArgumentParser()
p.add_argument("disk")
p.add_argument("--memory", default="128")
a = p.parse_args()
args = [os.environ.get("QEMU","qemu-system-x86_64"), "-machine","accel=tcg","-cpu","max","-m",a.memory,"-display","none","-monitor","none","-serial","stdio","-nic","none","-no-reboot","-drive",f"file={a.disk},format=raw,if=virtio,readonly=on"]
steps = [(b"appliance# ", "sh /root/probe"), (b"NIX_OK_42\r\n", "poweroff")]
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
                    vm.stdin.write((cmd+"\n").encode())
                    vm.stdin.flush()
        if steps or vm.poll() is None and b"Power down" not in log:
            raise SystemExit("boot probe incomplete")
        if vm.wait(timeout=5): raise SystemExit("QEMU failed")
    finally:
        if vm.poll() is None: vm.kill()
