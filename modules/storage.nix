{ config, lib, pkgs, ... }:
{
  fileSystems."/mnt/exthdd" = {
    device = "/dev/disk/by-uuid/9aff1ee9-0b2b-4636-8b85-371f6db8ae3f";
    fsType = "ext4";
    options = [
      "nofail"
      "x-systemd.automount"
      "x-systemd.device-timeout=10"
      "noatime"
    ];
  };

  # The rustfs quadlet mounts /srv/podman/data/rustfs/logs; keep that path
  # without moving the data off the external disk.
  fileSystems."/srv/podman/data/rustfs" = {
    device = "/mnt/exthdd/podman/rustfs";
    fsType = "none";
    options = [ "bind" "nofail" ];
  };

  # `d` adjusts ownership on every activation, not just at creation, and the
  # leading `-` keeps a missing drive from failing systemd-tmpfiles-setup.
  # Reaching this path is what triggers the automount.
  systemd.tmpfiles.rules = [
    "d- /mnt/exthdd/podman 2775 svc-podman media -"
    "d- /mnt/exthdd/podman/jellyfin 2775 svc-podman media -"
    "d- /mnt/exthdd/podman/jellyfin/downloads 2775 svc-podman media -"
    "d- /mnt/exthdd/podman/jellyfin/media 2775 svc-podman media -"
    "d- /mnt/exthdd/podman/jellyfin/media2 2775 svc-podman media -"
    "d- /mnt/exthdd/podman/nextcloud/data 2770 - - -"
  ];
}
