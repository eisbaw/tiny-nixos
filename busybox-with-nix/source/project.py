"""Populate the runtime file subset from the pinned NixOS toplevel and its tools."""
from pathlib import Path
import re, shutil, subprocess, sys
store = Path("/nix/store")
out = Path(sys.argv[1])
top = Path(sys.argv[2]).resolve()
def copy(path):
    dest = out / path.relative_to(store)
    dest.parent.mkdir(parents=True, exist_ok=True)
    if dest.exists() or dest.is_symlink():
        return
    if path.is_symlink():
        dest.symlink_to(path.readlink())
        copy((path.parent / path.readlink()).resolve())
        target = path.parent / path.readlink()
        if target.is_symlink():
            copy(target)
    else:
        shutil.copy2(path, dest)
def one(pattern):
    return next(store.glob(pattern))
def executable(path):
    copy(path)
    for dep in re.findall(r"/nix/store/[^\s]+", subprocess.check_output(["ldd",path], text=True)):
        copy(Path(dep))
for name in ["activate","prepare-root","nixos-version"]:
    copy(top/name)
for pattern in ["c08y*-etc-metadata.erofs","3sy8*-etc-os-release","2457*-mounts.sh","mhxn*-lib.sh","slv8*-local-cmds"]:
    copy(one(pattern))
(out / one("h1rg*-etc-lowerdir").name).mkdir()
for pattern in ["9g53*-bash-interactive-*/bin/bash","8fav*-bash-*/bin/bash","kcih*-util-linux-*-bin/bin/findmnt"]:
    executable(one(pattern))
copy(one("9g53*-bash-interactive-*/bin/sh"))
for pattern, commands in [("p7ip*-coreutils-9.11","chown chmod mkdir ln mv readlink env install"),("kcih*-util-linux-*-bin","mount mountpoint umount")]:
    d = out / one(pattern).name / "bin"
    d.mkdir(exist_ok=True,parents=True)
    for command in commands.split():
        (d/command).symlink_to("/bin/busybox")
