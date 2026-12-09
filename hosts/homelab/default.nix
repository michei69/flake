{ config, lib, pkgs, inputs, ... }:

{
  imports = [
    inputs.disko.nixosModules.disko
    ./disko.nix
    ./hardware.nix
    ../../modules/boot.nix
    ../../modules/kernel.nix
    ../../modules/storage.nix
    ../../modules/users.nix
    ../../modules/fish-miki.nix
    ../../modules/podman.nix
    ../../modules/net.nix
    ../../modules/apps.nix
    ../../modules/nextcloud.nix
    ../../modules/maintenance.nix
    ../../modules/opencode.nix
    ../../modules/samba.nix
  ];

  networking.hostName = "homelab";

  time.timeZone = "Europe/Bucharest";
  i18n.defaultLocale = "en_US.UTF-8";
  console.keyMap = "us";

  networking.networkmanager = {
    enable = true;
    insertNameservers = [ "1.1.1.1" "9.9.9.9" ];
    wifi.powersave = false;
  };

  # Never bump this. It pins state migrations, not the package set.
  system.stateVersion = "26.11";
}
