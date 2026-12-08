{ config, lib, ... }:

let
  envDir = "/srv/podman/env";

  proxied = upstream: extra: {
    listen = [{ addr = "127.0.0.1"; port = 80; }];
    locations."/" = {
      proxyPass = upstream;
      proxyWebsockets = true;
    };
    extraConfig = extra;
  };

  direct = name: upstream: {
    listen = [{ addr = "0.0.0.0"; port = 443; ssl = true; }];
    useACMEHost = name;
    locations."/" = {
      proxyPass = upstream;
      proxyWebsockets = true;
    };
  };

  proxiedVhosts = {
    "michei.dev" = {
      listen = [{ addr = "127.0.0.1"; port = 80; }];
      root = "/srv/www/blog";
      extraConfig = ''
        index index.html;
        error_page 404 /404.html;
      '';
      locations."/" = {
        tryFiles = "$uri $uri/ =404";
      };
      locations."/spacehey/" = {
        alias = "/srv/www/spacehey/";
        tryFiles = "$uri $uri/ =404";
      };
    };
    "git.michei.dev" = proxied "http://127.0.0.1:3101" "client_max_body_size 0;";
    "cloud.michei.dev" = {
      listen = [{ addr = "127.0.0.1"; port = 80; }];
      extraConfig = "client_max_body_size 2G;";
      locations = {
        "/" = {
          proxyPass = "http://127.0.0.1:8080";
          proxyWebsockets = true;
        };
        "/push/" = {
          proxyPass = "http://127.0.0.1:7867/";
          proxyWebsockets = true;
        };
        "/whiteboard/" = {
          proxyPass = "http://127.0.0.1:3002/";
          proxyWebsockets = true;
        };
        "/eurooffice/" = {
          proxyPass = "http://127.0.0.1:8081/";
          proxyWebsockets = true;
          extraConfig = ''
            proxy_set_header X-Forwarded-Prefix /eurooffice;
            proxy_set_header X-Forwarded-Proto https;
          '';
        };
      };
    };
    "temp.michei.dev" = proxied "http://127.0.0.1:30001" ''
      client_max_body_size 2G;
      limit_req zone=public burst=100 nodelay;
    '';
    "cdn.michei.dev" = proxied "http://127.0.0.1:9000" ''
      client_max_body_size 2G;
      limit_req zone=public burst=100 nodelay;
    '';
    "s.michei.dev" = proxied "http://127.0.0.1:30000" "limit_req zone=public burst=100 nodelay;";
    "games.michei.dev" = proxied "http://127.0.0.1:12322" "limit_req zone=public burst=100 nodelay;";
  };

  directVhosts = {
    "containers.michei.dev" = direct "containers.michei.dev" "http://127.0.0.1:3552";
    "home.michei.dev" = direct "home.michei.dev" "http://127.0.0.1:6789";
    "qui.michei.dev" = direct "qui.michei.dev" "http://127.0.0.1:7476";
    "jackett.michei.dev" = direct "jackett.michei.dev" "http://127.0.0.1:9117";
  };

  certDomains = [
    "containers.michei.dev"
    "home.michei.dev"
    "qui.michei.dev"
    "jackett.michei.dev"
  ];

  allVhosts = proxiedVhosts // directVhosts;
in
{
  security.acme = {
    acceptTerms = true;
    defaults.email = "abuse@michei.dev";
    certs = lib.genAttrs certDomains (domain: {
      inherit domain;
      dnsProvider = "cloudflare";
      credentialFiles."CLOUDFLARE_DNS_API_TOKEN_FILE" = "${envDir}/cloudflare-acme-token";
      group = "nginx";
    });
  };

  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    recommendedTlsSettings = true;

    appendHttpConfig = ''
      limit_req_zone $binary_remote_addr zone=public:100m rate=10r/s;
    '';

    virtualHosts = allVhosts // {
      "_" = {
        default = true;
        listen = [{ addr = "127.0.0.1"; port = 80; }];
        locations."/".return = "418";
      };
    };
  };

  services.cloudflared = {
    enable = true;
    tunnels.homelab = {
      credentialsFile = "${envDir}/cloudflared/credentials.json";
      default = "http_status:404";
      ingress = lib.mapAttrs' (hostname: _: lib.nameValuePair hostname {
        service = "http://127.0.0.1:80";
      }) proxiedVhosts;
    };
  };

  services.tailscale = {
    enable = true;
    openFirewall = true;
    authKeyFile = "${envDir}/tailscale/authkey";
    useRoutingFeatures = "server";
    extraUpFlags = [
      "--advertise-exit-node"
      "--ssh=false"
    ];
  };

  systemd.tmpfiles.rules = [
    "d /srv/www 0755 root root -"
    "d /srv/www/blog 0755 root root -"
    "d /srv/www/spacehey 0755 root root -"
  ];

  networking.firewall = {
    enable = true;
    allowedTCPPorts = [ 22 443 ];
    trustedInterfaces = [ config.services.tailscale.interfaceName ];
    logRefusedConnections = false;
  };
}
