{ config, lib, pkgs, ... }:

let
  htmlDir = "/srv/podman/data/nextcloud/html";

  notifyPush = pkgs.writeShellScript "notify-push" ''
    set -eu
    for p in ${htmlDir}/custom_apps/notify_push/bin/x86_64/notify_push ${htmlDir}/apps/notify_push/bin/x86_64/notify_push; do
      if [ -x "$p" ]; then
        exec "$p" --port 7867 ${htmlDir}/config/config.php
      fi
    done
    echo "notify_push binary not found; install the notify_push app first" >&2
    exit 0
  '';
in
{
  systemd.tmpfiles.rules = [
    # Apache runs as the container www-data (not svc-podman); keep the dirs
    # traversable without letting tmpfiles fight the image's chown.
    "d /srv/podman/data/nextcloud 0751 - - -"
    "d /srv/podman/data/nextcloud/html 0751 - - -"
    "d /srv/podman/data/nextcloud/postgres 0750 svc-podman media -"
    "d /srv/podman/data/nextcloud/redis 0750 svc-podman media -"
    "d /srv/podman/data/eurooffice 0750 svc-podman media -"
  ];

  systemd.services.nextcloud-secret = {
    description = "Generate Nextcloud stack secrets";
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
      if [ ! -s /srv/podman/env/nextcloud.env ]; then
        ( umask 027
          cat > /srv/podman/env/nextcloud.env <<EOF
POSTGRES_DB=nextcloud
POSTGRES_USER=nextcloud
POSTGRES_PASSWORD=$(openssl rand -hex 24)
NEXTCLOUD_ADMIN_USER=admin
NEXTCLOUD_ADMIN_PASSWORD=$(openssl rand -hex 16)
JWT_SECRET=$(openssl rand -hex 32)
EOF
        )
      fi
      chown root:media /srv/podman/env/nextcloud.env
      chmod 0640 /srv/podman/env/nextcloud.env
    '';
  };

  systemd.services.nextcloud-notify-push = {
    description = "Nextcloud notify_push";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    serviceConfig = {
      Type = "simple";
      User = "svc-podman";
      ExecStart = "${notifyPush}";
      Restart = "on-failure";
      RestartSec = "10s";
    };
  };
}
