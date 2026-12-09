{ config, lib, pkgs, ... }:
{
  # Single-purpose SMB server: /mnt/exthdd for miki only, full rwx.
  # The external disk is an automount; smbd reaches it (and thereby triggers
  # the automount) as root, then all file operations are forced to miki.
  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      global = {
        "workgroup" = "WORKGROUP";
        "server string" = "homelab";
        "security" = "user";
        "map to guest" = "Never";
        "server min protocol" = "SMB2_10";
        "load printers" = "no";
        "printcap name" = "/dev/null";
        "disable spoolss" = "yes";
        "usershare allow guests" = "no";
      };
      exthdd = {
        path = "/mnt/exthdd";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "valid users" = "miki";
        "force user" = "miki";
        "follow symlinks" = "yes";
        "wide links" = "no";
      };
    };
  };

  services.samba-wsdd.enable = true;
}
