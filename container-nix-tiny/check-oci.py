"""Validate a container image archive written by source/oci.py, independently of it.

Checks the OCI layout and the docker manifest.json agree, every blob's digest and size,
config diff_ids against the layer, and the layer's own invariants (root-owned, mtime 0,
relative names, hard links resolve, expected files and store paths present). Then writes
the layer tar and the image's Env so the caller can run the rootfs.

usage: check-oci.py IMAGE_ARCHIVE LAYER_OUT ENV_OUT STORE_PATH...
"""
import hashlib, json, posixpath, sys, tarfile

archive_path, layer_out, env_out, *store_paths = sys.argv[1:]
assert store_paths, "expected store paths on the command line"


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
for e in entries:
    check((e.uid, e.gid, e.mtime) == (0, 0, 0), f"{e.name}: uid/gid/mtime {e.uid}/{e.gid}/{e.mtime}")
    check(not e.name.startswith("/") and ".." not in e.name.split("/") and posixpath.normpath(e.name) == e.name,
          f"non-normalized name {e.name}")
    check(e.isdir() or e.isfile() or e.issym() or e.islnk(), f"{e.name}: unexpected type {e.type}")
    parent = posixpath.dirname(e.name)
    check(not parent or (parent in by_name and by_name[parent].isdir()), f"{e.name}: parent missing")
    if e.islnk():
        target = by_name.get(e.linkname)
        check(target is not None and target.isfile() and names.index(e.linkname) < names.index(e.name),
              f"{e.name}: hard link to missing or later entry {e.linkname}")

# Every hard link is a BusyBox applet: one data copy (the first name in sort order, `bin/[`)
# and every other name, bin/busybox and bin/sh included, links to it.
links = [e.name for e in entries if e.islnk()]
targets = {by_name[n].linkname for n in links}
check(len(targets) == 1, f"expected one hard-link group, got {sorted(targets)}")
(busybox,) = targets
check({"bin/busybox", "bin/sh"} <= set(links) | {busybox} and all(n.startswith("bin/") for n in links + [busybox]),
      "bin/busybox and bin/sh must be in the one bin/ hard-link group")
for required in ("etc/passwd", "etc/group", "etc/nix/nix.conf", "nix/var/nix/db/db.sqlite"):
    check(by_name.get(required) and by_name[required].isfile(), f"missing {required}")
check(by_name["tmp"].mode == 0o1777, "tmp must be mode 1777")
check("nix/var/nix/db/reserved" not in by_name, "gc-reserved-space ballast must not be shipped")
store = {n.split("/")[2] for n in names if n.startswith("nix/store/") and n.count("/") >= 2}
expected = {p.removeprefix("/nix/store/") for p in store_paths}
check(store == expected, f"store contents {sorted(store)} != {sorted(expected)}")

env = config["config"]["Env"]
check(all("=" in v and not any(c.isspace() for c in v) for v in env), "Env entries must be NAME=VALUE without spaces")
path = dict(v.split("=", 1) for v in env)["PATH"].split(":")
for directory in path:
    check(directory.lstrip("/") in by_name, f"PATH entry {directory} not in the layer")
with open(env_out, "w") as f:
    f.write("\n".join(env) + "\n")
print(f"OCI_FORMAT_OK layer={len(layer)} entries={len(entries)} hardlinks={len(links)} "
      f"config={manifest['config']['digest']} layer_digest={manifest['layers'][0]['digest']}")
