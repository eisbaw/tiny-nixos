# Minimal OCI/Docker image: nix-tiny's static LTO musl Nix, a trimmed static BusyBox, the CA
# bundle and a registered store database. No kernel, initrd or bootloader.
{ pkgs ? import (import ./pin.nix) { } }:
let
  inherit (pkgs) lib runCommand;
  nix = (import ./nix.nix { inherit pkgs; }).cli;
  busybox = import ./busybox.nix { inherit pkgs; };
  # Only the CA bundle file from cacert (as in nix-tiny).
  caBundle = runCommand "ca-bundle" { } "install -Dm444 ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt $out/ca-bundle.crt";
  closure = pkgs.closureInfo { rootPaths = [ nix caBundle ]; };
  mkrootfs = pkgs.replaceVars ./source/mkrootfs {
    inherit nix caBundle closure busybox;
    nixConf = "${./source/nix.conf}";
    sqlite = lib.getBin pkgs.sqlite;
  };
  refName = "localhost/container-nix-tiny:latest";
  # The OCI image config minus `rootfs`, which source/oci.py derives from the layer.
  imageConfig = {
    architecture = "amd64";
    os = "linux";
    created = "1970-01-01T00:00:00Z";
    config = {
      Env = [ "PATH=${nix}/bin:/bin" "NIX_SSL_CERT_FILE=${caBundle}/ca-bundle.crt" "HOME=/root" ];
      Cmd = [ "/bin/sh" ];
      WorkingDir = "/root";
    };
  };

  # Uncompressed single-layer archive; the compressed forms below are derived from it.
  tar = runCommand "container-nix-tiny.tar" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    mkdir rootfs
    bash ${mkrootfs} rootfs store
    python3 ${./source/oci.py} rootfs ${pkgs.writeText "config.json" (builtins.toJSON imageConfig)} ${refName} $out
  '';
  gzip = src: name: runCommand name { } "gzip -9 -n <${src} >$out";
  xz = src: name: runCommand name { nativeBuildInputs = [ pkgs.xz ]; } "xz -9e -T1 <${src} >$out";
  image = gzip tar "container-nix-tiny.tar.gz";
  imageXz = xz tar "container-nix-tiny.tar.xz";

  # Hypothesis comparison: the same rootfs through dockerTools (store paths as separate layers,
  # customisation layer tarred with --hard-dereference). `compressor = "none"` so both archives
  # can go through the same gzip/xz; layeredStock is what buildLayeredImage ships by default (pigz -6).
  layeredArgs = {
    name = "localhost/container-nix-tiny-layered";
    tag = "latest";
    inherit (imageConfig) config;
    extraCommands = "bash ${mkrootfs} . nostore";
  };
  layeredTar = pkgs.dockerTools.buildLayeredImage (layeredArgs // { compressor = "none"; });
  layeredStock = pkgs.dockerTools.buildLayeredImage layeredArgs;
  layered = {
    tar = layeredTar;
    gz = gzip layeredTar "container-nix-tiny-layered.tar.gz";
    xz = xz layeredTar "container-nix-tiny-layered.tar.xz";
    stock = layeredStock;
  };

  sizes = runCommand "container-nix-tiny-sizes" { nativeBuildInputs = [ pkgs.python3 ]; } ''
    row() { printf '%-26s %10d\n' "$1" "$(stat -L -c %s "$2")" >>$out; }
    echo "single  $(python3 ${./source/layer-sizes.py} ${tar})" >>$out
    echo "layered $(python3 ${./source/layer-sizes.py} ${layered.tar})" >>$out
    row single.tar ${tar}
    row single.tar.gz ${image}
    row single.tar.xz ${imageXz}
    row layered.tar ${layered.tar}
    row layered.tar.gz ${layered.gz}
    row layered.tar.xz ${layered.xz}
    row layered-stock.tar.gz ${layered.stock}
    row nix ${nix}/bin/nix
    row busybox ${busybox}/bin/busybox
    row ca-bundle.crt ${caBundle}/ca-bundle.crt
  '';

  # Format validation of both compressed archives, then the extracted rootfs runs the probe in
  # a user+mount+pid namespace chroot (the build sandbox allows nesting), Nix sandbox required.
  check = runCommand "container-nix-tiny-check" {
    nativeBuildInputs = [ pkgs.python3 pkgs.util-linux ];
  } ''
    set -o pipefail
    python3 ${./check-oci.py} ${imageXz} layer-xz.tar env-xz ${nix} ${caBundle} | tee $out
    python3 ${./check-oci.py} ${image} layer.tar env ${nix} ${caBundle} | tee -a $out
    cmp layer.tar layer-xz.tar
    mkdir root
    unshare -Ur tar -C root -xpf layer.tar
    mkdir root/proc root/dev
    # Like runc: the root is a mount point and entered with pivot_root (Nix's sandbox probe
    # remounts / private, which fails under a plain chroot). The old root is detached with a
    # static BusyBox: a dynamic umount can't find its loader once / has moved.
    # An unprivileged `unshare -Ur` must deny setgroups(2), so Nix (root here) can't drop
    # supplementary groups; runtimes that map ids via newgidmap (rootless podman) can.
    unshare -Urmpf --kill-child sh -c '
      set -eu
      set -- $(cat env)
      mount --bind root root
      mount -t proc proc root/proc
      mount --rbind /dev root/dev
      mkdir root/.old-root
      cd root
      pivot_root . .old-root
      /.old-root${pkgs.pkgsStatic.busybox}/bin/busybox umount -l /.old-root
      /bin/rmdir /.old-root
      exec /bin/env -i "$@" PROBE_REQUIRE_SANDBOX=1 \
        "NIX_CONFIG=require-drop-supplementary-groups = false" /bin/sh -s
    ' <${./source/probe} 2>&1 | tee -a $out
    for marker in OCI_FORMAT_OK BUILD_UNSANDBOXED_OK BUILD_SANDBOXED_OK CONTAINER_OK; do
      grep -q "^$marker" $out || { echo "missing $marker" >&2; exit 1; }
    done
  '';
in
image.overrideAttrs {
  passthru = { inherit tar imageXz layered sizes check nix busybox caBundle mkrootfs; };
}
