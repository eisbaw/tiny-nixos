"""Validate a container image archive written by source/oci.py, independently of it.

Checks the OCI layout and the docker manifest.json agree, every blob's digest and size,
config diff_ids against the layer, and the layer's own invariants (root-owned, mtime 0,
relative names, hard links resolve, exactly the system closure in the store, none of the
excluded boot/perl packages, the activation symlinks, PATH and Cmd resolvable inside the
layer). Then writes the layer tar so the caller can run the rootfs.
(Adapted from ../container-nix-tiny/check-oci.py; the format checks are unchanged.)

usage: check-oci.py IMAGE_ARCHIVE LAYER_OUT TOPLEVEL STORE_PATHS_FILE
"""
import hashlib, json, posixpath, re, sys, tarfile

archive_path, layer_out, toplevel, store_paths_file = sys.argv[1:]
store_paths = open(store_paths_file).read().split()
assert toplevel in store_paths, "the toplevel must be in its own closure"
# Negative space of this variant: no kernel, initrd, bootloader, ext4 tools, kmod, hardware
# database, Perl or Python (nixos-rebuild) in the image.
FORBIDDEN = re.compile(r"^[a-z0-9]{32}-(linux-[0-9]|initrd|grub|syslinux|e2fsprogs|kmod|.*perl|.*hwdb|python)")
SYMLINK_HOPS_MAX = 40


def fail(message):
    sys.exit(f"check-oci: {message}")


def check(condition, message):
    if not condition:
        fail(message)


with tarfile.open(archive_path, "r:*") as archive:
    members = {m.name: m for m in archive.getmembers()}
    files = {n: archive.extractfile(m).read() for n, m in members.items() if m.isfile()}
dirs = {n for n, m in members.items() if m.isdir()}
check(dirs == {"blobs", "blobs/sha256"}, f"unexpected directories {sorted(dirs)}")
check(len(members) == len(dirs) + len(files), "archive has non-regular, non-directory entries")


def blob(desc, media_type):
    check(desc["mediaType"] == media_type, f"media type {desc['mediaType']} != {media_type}")
    algorithm, digest = desc["digest"].split(":")
    check(algorithm == "sha256", f"digest algorithm {algorithm}")
    data = files.get(f"blobs/sha256/{digest}")
    check(data is not None, f"missing blob {digest}")
    check(hashlib.sha256(data).hexdigest() == digest, f"blob {digest} content does not match its digest")
    check(len(data) == desc["size"], f"blob {digest} size {len(data)} != {desc['size']}")
    return data


check(json.loads(files["oci-layout"]) == {"imageLayoutVersion": "1.0.0"}, "oci-layout")
index = json.loads(files["index.json"])
check(index["schemaVersion"] == 2 and len(index["manifests"]) == 1, "index.json must list one manifest")
manifest = json.loads(blob(index["manifests"][0], "application/vnd.oci.image.manifest.v1+json"))
check(manifest["schemaVersion"] == 2 and len(manifest["layers"]) == 1, "manifest must have one layer")
config = json.loads(blob(manifest["config"], "application/vnd.oci.image.config.v1+json"))
layer = blob(manifest["layers"][0], "application/vnd.oci.image.layer.v1.tar")

check((config["os"], config["architecture"]) == ("linux", "amd64"), "platform must be linux/amd64")
check(config["rootfs"] == {"type": "layers", "diff_ids": ["sha256:" + hashlib.sha256(layer).hexdigest()]},
      "config diff_ids do not match the uncompressed layer")

docker = json.loads(files["manifest.json"])
check(len(docker) == 1, "manifest.json must list one image")
check(docker[0]["Config"] == "blobs/sha256/" + manifest["config"]["digest"].split(":")[1], "manifest.json Config")
check(docker[0]["Layers"] == ["blobs/sha256/" + manifest["layers"][0]["digest"].split(":")[1]], "manifest.json Layers")
ref = index["manifests"][0]["annotations"]["io.containerd.image.name"]
check(docker[0]["RepoTags"] == [ref], "manifest.json RepoTags differ from index.json")

referenced = {"oci-layout", "index.json", "manifest.json"} | {
    "blobs/sha256/" + d["digest"].split(":")[1] for d in (index["manifests"][0], manifest["config"], manifest["layers"][0])}
check(set(files) == referenced, f"unreferenced or missing files: {sorted(set(files) ^ referenced)}")

with open(layer_out, "wb") as f:
    f.write(layer)
with tarfile.open(layer_out) as tar:
    entries = tar.getmembers()
names = [e.name for e in entries]
check(len(names) == len(set(names)), "duplicate layer entries")
check(names == sorted(names, key=lambda n: n.split("/")), "layer entries are not sorted")
by_name = {e.name: e for e in entries}
position = {n: i for i, n in enumerate(names)}
for e in entries:
    check((e.uid, e.gid, e.mtime) == (0, 0, 0), f"{e.name}: uid/gid/mtime {e.uid}/{e.gid}/{e.mtime}")
    check(not e.name.startswith("/") and ".." not in e.name.split("/") and posixpath.normpath(e.name) == e.name,
          f"non-normalized name {e.name}")
    check(e.isdir() or e.isfile() or e.issym() or e.islnk(), f"{e.name}: unexpected type {e.type}")
    check(not e.mode & 0o6000, f"{e.name}: setuid/setgid bit")
    parent = posixpath.dirname(e.name)
    check(not parent or (parent in by_name and by_name[parent].isdir()), f"{e.name}: parent missing")
    if e.islnk():
        target = by_name.get(e.linkname)
        check(target is not None and target.isfile() and position[e.linkname] < position[e.name],
              f"{e.name}: hard link to missing or later entry {e.linkname}")


def resolve(path):
    """Resolve an absolute path through the layer's symlinks, like the kernel in the container."""
    parts, done, hops = path.strip("/").split("/"), [], 0
    while parts:
        part = parts.pop(0)
        if part in ("", "."):
            continue
        if part == "..":
            done = done[:-1]
            continue
        name = "/".join(done + [part])
        e = by_name.get(name)
        check(e is not None, f"{path}: {name} not in the layer")
        if e.issym():
            hops += 1
            check(hops <= SYMLINK_HOPS_MAX, f"{path}: too many symlinks")
            target = e.linkname
            parts = target.strip("/").split("/") + parts
            done = [] if target.startswith("/") else done
        else:
            done.append(part)
    return by_name["/".join(done)] if done else None


def symlink(name, target):
    e = by_name.get(name)
    check(e is not None and e.issym() and e.linkname == target, f"{name} must be a symlink to {target}")


store = {n.split("/")[2] for n in names if n.startswith("nix/store/") and n.count("/") >= 2}
expected = {p.removeprefix("/nix/store/") for p in store_paths}
check(store == expected, f"store contents differ from the closure: {sorted(store ^ expected)}")
forbidden = sorted(p for p in store if FORBIDDEN.match(p))
check(not forbidden, f"excluded packages in the image: {forbidden}")

symlink("run/current-system", toplevel)
symlink("nix/var/nix/profiles/system-1-link", toplevel)
symlink("nix/var/nix/profiles/system", "system-1-link")
for required in ("bin/sh", "usr/bin/env", "etc/os-release", "etc/profile", "run/current-system/sw/bin/bash"):
    e = resolve("/" + required)
    check(e is not None and e.isfile(), f"/{required} does not resolve to a file")
# Container runtimes bind-mount over these; a symlink would redirect the mount into the store.
check("etc/resolv.conf" not in by_name or by_name["etc/resolv.conf"].isfile(), "etc/resolv.conf must not be a symlink")
for required, mode in (("etc/passwd", 0o644), ("etc/group", 0o644), ("etc/shadow", 0o000),
                       ("etc/hosts", 0o644), ("etc/hostname", 0o644),
                       ("nix/var/nix/db/db.sqlite", None)):
    e = by_name.get(required)
    check(e is not None and e.isfile() and mode in (None, e.mode), f"{required} must be a regular file, mode {mode}")
for directory, mode in (("tmp", 0o1777), ("var/tmp", 0o1777), ("root", 0o700)):
    check(by_name[directory].isdir() and by_name[directory].mode == mode, f"{directory} must be mode {mode:o}")
check("nix/var/nix/db/reserved" not in by_name, "gc-reserved-space ballast must not be shipped")

env = dict(v.split("=", 1) for v in config["config"]["Env"])
for directory in env["PATH"].split(":"):
    e = resolve(directory)
    check(e is not None and e.isdir(), f"PATH entry {directory} is not a directory in the layer")
cmd = resolve(config["config"]["Cmd"][0])
check(cmd is not None and cmd.isfile() and cmd.mode & 0o111, f"Cmd {config['config']['Cmd'][0]} is not executable")

links = sum(1 for e in entries if e.islnk())
print(f"OCI_FORMAT_OK layer={len(layer)} entries={len(entries)} hardlinks={links} store_paths={len(store)} "
      f"config={manifest['config']['digest']} layer_digest={manifest['layers'][0]['digest']}")
