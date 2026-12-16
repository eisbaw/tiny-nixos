"""Materialize a NixOS etc tree (config.system.build.etc) as a plain /etc directory.

This is the layout NixOS's /etc overlay presents (etc.nix: etc-metadata.erofs over
etc-lowerdir), which a container can't mount unprivileged, produced once at image build
time instead: every entry is a symlink to its store source, except entries with a
non-symlink mode (`.mode` sidecar), which become regular files with that mode. Unlike
setup-etc.pl there is no /etc/static indirection: the image never switches generations.

Ownership can't be represented here (the image writer makes every entry root-owned), so a
copied entry owned by anyone but root is an error, not a silent chown.

usage: setup-etc.py ETC_TREE OUT_DIR
"""
import os, shutil, stat, sys

SIDECARS = (".mode", ".uid", ".gid")
ROOT_OWNER = {"+0", "0", "root"}

etc_tree, out_dir = sys.argv[1:]


def read_sidecar(path):
    with open(path) as f:
        return f.read().strip()


def populate(src_dir, dst_dir):
    names = sorted(os.listdir(src_dir))
    links = {n for n in names if stat.S_ISLNK(os.lstat(os.path.join(src_dir, n)).st_mode)}
    for name in names:
        src, dst = os.path.join(src_dir, name), os.path.join(dst_dir, name)
        if any(name.endswith(s) and name[: -len(s)] in links for s in SIDECARS):
            continue  # metadata of the symlink handled below
        st = os.lstat(src)
        if stat.S_ISDIR(st.st_mode):
            os.mkdir(dst, 0o755)
            populate(src, dst)
            continue
        if not stat.S_ISLNK(st.st_mode):
            sys.exit(f"setup-etc: {src}: expected a symlink or directory in the etc tree")
        target = os.readlink(src)
        mode_file = src + ".mode"
        mode = read_sidecar(mode_file) if os.path.exists(mode_file) else "symlink"
        if mode in ("symlink", "direct-symlink"):
            os.symlink(target, dst)
            continue
        owner = (read_sidecar(src + ".uid"), read_sidecar(src + ".gid"))
        if not (owner[0] in ROOT_OWNER and owner[1] in ROOT_OWNER):
            sys.exit(f"setup-etc: {name}: owner {owner} is not root, which the image can't represent")
        if not os.path.isfile(target):
            sys.exit(f"setup-etc: {name}: copied entry {target} is not a regular file")
        shutil.copyfile(target, dst)
        os.chmod(dst, int(mode, 8))


assert os.path.isdir(etc_tree), f"{etc_tree} is not a directory"
os.makedirs(out_dir, exist_ok=False)
os.chmod(out_dir, 0o755)
populate(etc_tree, out_dir)
