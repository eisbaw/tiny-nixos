{ pkgs ? import ./pkgs {} }:
(pkgs.nixos ({ lib, modulesPath, ... }: {
  imports = [ (modulesPath + "/profiles/image-based-appliance.nix") (modulesPath + "/profiles/perlless.nix") ];
  system.stateVersion = "26.05";
  system.activationScripts.modprobe.text = lib.mkForce ""; # Drivers are built into the deployed kernel.
  boot.loader.grub.enable = false;
  fileSystems."/" = { device = "tmpfs"; fsType = "tmpfs"; };
  fileSystems."/nix/store" = { device = "/dev/vda2"; fsType = "squashfs"; neededForBoot = true; };
  users.allowNoPasswordLogin = true;
  boot.initrd.includeDefaultModules = false;
  boot.initrd.availableKernelModules = [ "virtio_pci" "virtio_blk" "squashfs" ];
  boot.supportedFilesystems = lib.mkForce [ "squashfs" ];
  networking.useNetworkd = false;
  networking.useDHCP = false;
  networking.firewall.enable = false;
  services.getty.autologinUser = "root";
  security.sudo.enable = false;
  systemd.services.size-probe = {
    wantedBy = [ "multi-user.target" ];
    serviceConfig.Type = "oneshot";
    script = ''
      echo "NIXOS-SIZE-PROBE $(readlink /proc/1/exe) $(cat /etc/os-release | head -1)" > /dev/ttyS0
    '';
  };
})).config.system.build
