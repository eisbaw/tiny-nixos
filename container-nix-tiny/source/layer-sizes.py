"""Print a docker-archive's layer count and the sum of its layers compressed one by one, which
is what a registry push transfers and stores (each layer is its own gzip blob).

usage: layer-sizes.py ARCHIVE.tar
"""
import gzip, json, lzma, sys, tarfile

with tarfile.open(sys.argv[1]) as archive:
    (image,) = json.load(archive.extractfile("manifest.json"))
    layers = [archive.extractfile(name).read() for name in image["Layers"]]
gz = sum(len(gzip.compress(layer, compresslevel=9, mtime=0)) for layer in layers)
xz = sum(len(lzma.compress(layer, preset=9 | lzma.PRESET_EXTREME)) for layer in layers)
print(f"layers={len(layers)} per-layer-gz={gz} per-layer-xz={xz}")
