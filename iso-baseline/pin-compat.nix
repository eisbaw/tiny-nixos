# Everything iso-baseline changes in the gist's configuration, kept out of iso.nix so that
# file stays a byte-for-byte copy of the gist's module. Each item restores what the gist's
# nixpkgs (master, summer 2026) does by itself; none is a new size trick.
{ lib, modulesPath, ... }:
{
  # Backport nixpkgs b9ce8900b0 "nixos/getty: do not conditionalize on console" (#480686,
  # 2026-06-22, after the 26.05 branch-off). On the pin the whole getty module sits under
  # `mkIf config.console.enable`, so the gist's `console.enable = false` drops every getty
  # unit: the ISO boots to multi-user.target with no login prompt and the autologin never
  # happens. Evaluating the pinned module as if console.enable were true is exactly that
  # one-line upstream change; nothing else in the module reads console.*.
  disabledModules = [ "services/ttys/getty.nix" ];
  imports = [
    (args@{ config, lib, pkgs, ... }: import (modulesPath + "/services/ttys/getty.nix")
      (args // { config = config // { console = config.console // { enable = true; }; }; }))
  ];

  # Backport nixpkgs 3eaafe4d48 "nixos/etc-overlay: ship empty /etc/machine-id on immutable
  # /etc" and 86a665d5b6 (both 2026-06-26, after the 26.05 branch-off), copied from master's
  # etc-activation.nix. Without it the pinned immutable /etc overlay has no machine-id, which
  # systemd reports as "System cannot boot: Missing /etc/machine-id and /etc/ is read-only",
  # and dbus-broker-launch (sd_id128_get_machine: ENOENT) and dbus.socket fail. An empty file
  # makes systemd bind-mount a transient /run/machine-id over it.
  environment.etc.machine-id = lib.mkDefault { text = ""; mode = "0444"; };
  # The upstream unit's ConditionPathIsReadWrite=/etc is always false here; the empty first
  # value resets all conditions (attrset keys serialise in order, ConditionFirstBoot first).
  systemd.services.systemd-machine-id-commit.unitConfig = {
    ConditionFirstBoot = lib.mkDefault [ "" "true" ];
    ConditionPathIsMountPoint = lib.mkDefault "/etc/machine-id";
  };

  # The default is `builtins.pathExists <root's nixos channel>/programs.sqlite`, decided at
  # eval time on the build host: with a root channel (as on this repo's build host) it
  # enables command-not-found and pulls Perl + DBI + DBD-SQLite + sqlite (+67 MiB closure,
  # +16 MiB ISO).
  # The gist's closure has no Perl, so its host had no channel. Pin it off so the ISO does
  # not depend on the machine that evaluates it.
  programs.command-not-found.enable = false;
}
