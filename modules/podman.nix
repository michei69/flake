{ config, lib, pkgs, ... }:

let
  svcUid = config.users.users.svc-podman.uid;
  runtimeDir = "/run/user/${toString svcUid}";

  buildScript = pkgs.writeShellApplication {
    name = "container-build";
    runtimeInputs = with pkgs; [
      git
      podman
      systemd
      coreutils
    ];
    text = builtins.readFile ./container-build.sh;
  };

  quadlets = pkgs.runCommandLocal "podman-quadlets" { } ''
    mkdir -p $out/users/${toString svcUid}
    ln -s ${../containers/adguard.container} $out/users/${toString svcUid}/adguard.container
    ln -s ${../containers/arcane.container} $out/users/${toString svcUid}/arcane.container
    ln -s ${../containers/bazarr.container} $out/users/${toString svcUid}/bazarr.container
    ln -s ${../containers/cleanuparr.container} $out/users/${toString svcUid}/cleanuparr.container
    ln -s ${../containers/flaresolverr.container} $out/users/${toString svcUid}/flaresolverr.container
    ln -s ${../containers/forgejo.container} $out/users/${toString svcUid}/forgejo.container
    ln -s ${../containers/hermes.container} $out/users/${toString svcUid}/hermes.container
    ln -s ${../containers/hermes-furballs.container} $out/users/${toString svcUid}/hermes-furballs.container
    ln -s ${../containers/hermes-rowen.container} $out/users/${toString svcUid}/hermes-rowen.container
    ln -s ${../containers/homepage.container} $out/users/${toString svcUid}/homepage.container
    ln -s ${../containers/jackett.container} $out/users/${toString svcUid}/jackett.container
    ln -s ${../containers/jellyfin.container} $out/users/${toString svcUid}/jellyfin.container
    ln -s ${../containers/prowlarr.container} $out/users/${toString svcUid}/prowlarr.container
    ln -s ${../containers/qbittorrent.container} $out/users/${toString svcUid}/qbittorrent.container
    ln -s ${../containers/qui.container} $out/users/${toString svcUid}/qui.container
    ln -s ${../containers/radarr.container} $out/users/${toString svcUid}/radarr.container
    ln -s ${../containers/seerr.container} $out/users/${toString svcUid}/seerr.container
    ln -s ${../containers/sonarr.container} $out/users/${toString svcUid}/sonarr.container
    ln -s ${../containers/media.network} $out/users/${toString svcUid}/media.network
    ln -s ${../containers/cloud.network} $out/users/${toString svcUid}/cloud.network
    ln -s ${../containers/nextcloud.container} $out/users/${toString svcUid}/nextcloud.container
    ln -s ${../containers/nextcloud-db.container} $out/users/${toString svcUid}/nextcloud-db.container
    ln -s ${../containers/nextcloud-redis.container} $out/users/${toString svcUid}/nextcloud-redis.container
    ln -s ${../containers/whiteboard.container} $out/users/${toString svcUid}/whiteboard.container
    ln -s ${../containers/eurooffice.container} $out/users/${toString svcUid}/eurooffice.container
    ln -s ${../containers/ripfetch.container} $out/users/${toString svcUid}/ripfetch.container
    ln -s ${../containers/chrome-api.container} $out/users/${toString svcUid}/chrome-api.container
    ln -s ${../containers/plik.container} $out/users/${toString svcUid}/plik.container
    ln -s ${../containers/shlink.container} $out/users/${toString svcUid}/shlink.container
    ln -s ${../containers/rustfs.container} $out/users/${toString svcUid}/rustfs.container
    ln -s ${../containers/syncthing.container} $out/users/${toString svcUid}/syncthing.container
  '';
in
{
  virtualisation.podman = {
    enable = true;
    dockerCompat = false;
  };

  boot.kernel.sysctl."net.ipv4.ip_unprivileged_port_start" = 22;

  environment.etc."containers/systemd".source = quadlets;

  systemd.tmpfiles.rules = [
    # Root-owned: tmpfiles refuses ("unsafe path transition") to chown anything
    # under a directory owned by a non-root user when ownership changes again.
    "d /srv/podman 0750 root media -"
    "d /srv/podman/home 0750 svc-podman media -"
    "L+ /srv/podman/quadlet - - - - ${quadlets}"
    "d /srv/podman/env 0750 root media -"
    "d /srv/podman/env/cloudflared 0700 root root -"
    "d /srv/podman/env/tailscale 0700 root root -"
    "f /srv/podman/env/qbittorrent.env 0640 root media -"
    "f /srv/podman/env/hermes.env 0640 root media -"
    "f /srv/podman/env/hermes-main.env 0640 root media -"
    "f /srv/podman/env/hermes-furballs.env 0640 root media -"
    "f /srv/podman/env/hermes-rowen.env 0640 root media -"
    "f /srv/podman/env/ripfetch.env 0640 root media -"
    "d /srv/podman/src 0750 svc-podman media -"
    "C /srv/podman/src/ripfetch.Dockerfile 0644 root root - ${./ripfetch.Dockerfile}"
    "d /srv/podman/data/ripfetch 0750 svc-podman media -"
    "f /srv/podman/data/ripfetch/data.db 0640 svc-podman media -"
    "d /srv/podman/data 0755 root root -"
    "d /srv/podman/data/adguard 0750 svc-podman media -"
    "d /srv/podman/data/adguard/work 0750 svc-podman media -"
    "d /srv/podman/data/adguard/conf 0750 svc-podman media -"
    "d /srv/podman/data/arcane 0750 svc-podman media -"
    "d /srv/podman/data/bazarr 0750 svc-podman media -"
    "d /srv/podman/data/cleanuparr 0750 svc-podman media -"
    # forgejo runs as git (uid 1002 inside) while the image init chowns the
    # mount root to root:root; 0751 lets git traverse it without chown games.
    "d /srv/podman/data/forgejo 0751 svc-podman media -"
    "d /srv/podman/data/hermes 0755 root root -"
    "C /srv/podman/data/hermes/hermes-sudo-init.sh 0755 root root - ${./hermes-sudo-init.sh}"
    "d /srv/podman/data/homepage 0750 svc-podman media -"
    "d /srv/podman/data/homepage/config 0750 svc-podman media -"
    "d /srv/podman/data/jackett 0750 svc-podman media -"
    "d /srv/podman/data/jellyfin 0750 svc-podman media -"
    "d /srv/podman/data/jellyfin-cache 0750 svc-podman media -"
    "d /srv/podman/data/prowlarr 0750 svc-podman media -"
    "d /srv/podman/data/qbittorrent 0750 svc-podman media -"
    "d /srv/podman/data/qbittorrent/config 0750 svc-podman media -"
    "d /srv/podman/data/qui 0750 svc-podman media -"
    "d /srv/podman/data/radarr 0750 svc-podman media -"
    "d /srv/podman/data/seerr 0750 svc-podman media -"
    "d /srv/podman/data/sonarr 0750 svc-podman media -"
  ];

  systemd.services.arcane-secret = {
    description = "Generate the Arcane encryption key";
    wantedBy = [ "multi-user.target" ];
    before = [ "multi-user.target" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    path = [
      pkgs.openssl
      pkgs.coreutils
    ];
    script = ''
      set -eu
      install -d -m 0750 -o root -g media /srv/podman/env
      if [ ! -s /srv/podman/env/arcane.env ]; then
        ( umask 027; printf 'ARCANE_ENCRYPTION_KEY=hex:%s\n' "$(openssl rand -hex 32)" > /srv/podman/env/arcane.env )
      fi
      chown root:media /srv/podman/env/arcane.env
      chmod 0640 /srv/podman/env/arcane.env
    '';
  };

  systemd.services.podman-auto-update = {
    description = "Update rootless podman containers";
    serviceConfig = {
      Type = "oneshot";
      User = "svc-podman";
      ExecStart = "${pkgs.podman}/bin/podman auto-update";
      Environment = [
        "HOME=/srv/podman/home"
        "XDG_RUNTIME_DIR=${runtimeDir}"
        "DBUS_SESSION_BUS_ADDRESS=unix:path=${runtimeDir}/bus"
      ];
    };
  };

  systemd.services.container-build = {
    description = "Build local container images (ripfetch, chrome-api)";
    serviceConfig = {
      Type = "oneshot";
      User = "svc-podman";
      ExecStart = "${buildScript}/bin/container-build";
      Environment = [
        "HOME=/srv/podman/home"
        "XDG_RUNTIME_DIR=${runtimeDir}"
        "DBUS_SESSION_BUS_ADDRESS=unix:path=${runtimeDir}/bus"
      ];
    };
  };

  systemd.timers.container-build = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnBootSec = "2min";
      OnUnitActiveSec = "1d";
      Persistent = true;
      RandomizedDelaySec = "1min";
    };
  };

  systemd.timers.podman-auto-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };

  environment.systemPackages = [ pkgs.podman ];
}
