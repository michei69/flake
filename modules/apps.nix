{ config, lib, pkgs, ... }:

{
  systemd.tmpfiles.rules = [
    "d /srv/podman/data/plik 0750 svc-podman media -"
    "d /srv/podman/data/plik/data 0750 svc-podman media -"
    "C+ /srv/podman/data/plik/plikd.cfg 0644 root root - ${./plikd.cfg}"
    "C /srv/podman/data/plik/webapp 0755 root root - ${./plik-webapp}"
    "d /srv/podman/data/shlink 0750 svc-podman media -"
    "d /srv/podman/data/syncthing 0750 svc-podman media -"
    "f /srv/podman/env/shlink.env 0640 root media -"
    "f /srv/podman/env/rustfs.env 0640 root media -"
  ];
}
