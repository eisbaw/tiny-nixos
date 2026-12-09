from pathlib import Path
import os,subprocess,sys
root=Path(sys.argv[1])
full,=root.glob("*-coreutils-full-*/bin")
basic,=root.glob("*-coreutils-9.11/bin/coreutils")
applets=set(subprocess.check_output([sys.argv[2],"--list"],text=True).splitlines())
count=0
for link in sorted(full.iterdir()):
    if link.is_symlink() and os.readlink(link)=="coreutils" and link.name in applets:
        link.unlink()
        link.symlink_to("/bin/busybox")
        count+=1
multi=full/"coreutils"
multi.unlink()
multi.symlink_to(os.path.relpath(basic,full))
print(count,"BusyBox applets")
