{ config, lib, pkgs, ... }:

let
  cfgDir = "/home/serveragent/.config/opencode";

  graymatter = pkgs.callPackage ../pkgs/graymatter.nix { };

  opencodeConfig = pkgs.writeText "opencode.json" (builtins.toJSON {
    "$schema" = "https://opencode.ai/config.json";
    model = "opencode-go/deepseek-v4.1-flash";
    default_agent = "maintenance";
    instructions = [ "~/AGENTS.md" ];
    mcp.servers.graymatter = {
      type = "local";
      command = [
        "${graymatter}/bin/graymatter"
        "--dir"
        "/home/serveragent/.graymatter"
        "mcp"
        "serve"
        "--no-create"
      ];
      cwd = "/home/serveragent";
      codemode = false;
      pool = true;
      timeout = {
        startup = 45000;
        execution = 60000;
      };
    };
  });

  weeklyScript = pkgs.writeShellApplication {
    name = "opencode-weekly";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      gnused
      gnugrep
      gawk
      jq
      curl
      sqlite
      systemd
      procps
      podman
      opencode
    ];
    text = builtins.readFile ./opencode/weekly.sh;
  };

  opencodeRemote = pkgs.writeShellScriptBin "opencode" ''
    set -eu
    env_file=/etc/opencode/env
    if [ ! -r "$env_file" ]; then
      echo "opencode: cannot read $env_file" >&2
      exit 1
    fi
    password=
    while IFS= read -r line; do
      case "$line" in
        OPENCODE_SERVER_PASSWORD=*) password=''${line#OPENCODE_SERVER_PASSWORD=} ;;
      esac
    done < "$env_file"
    if [ -z "$password" ]; then
      echo "opencode: no password in $env_file" >&2
      exit 1
    fi
    OPENCODE_PASSWORD="$password" exec ${lib.getExe pkgs.opencode} --server http://127.0.0.1:4096 "$@"
  '';
in
{
  environment.systemPackages = [
    pkgs.opencode
    graymatter
    pkgs.ripgrep
    pkgs.fd
  ];

  # Shadows the system opencode for miki only.
  users.users.miki.packages = [ opencodeRemote ];

  systemd.tmpfiles.rules = [
    # tmpfiles creates missing parents as root, and then refuses to descend into
    # a root-owned directory inside a user's home ("unsafe path transition"), so
    # .config has to be declared first. serveragent's group is "users" (the
    # isNormalUser default); "serveragent" is not a group and never was.
    "d /home/serveragent/.config 0755 serveragent users -"
    "d ${cfgDir} 0755 serveragent opencode -"
    "d ${cfgDir}/agents 0755 serveragent opencode -"
    "d ${cfgDir}/secrets 0700 serveragent users -"
    "L+ ${cfgDir}/opencode.json - - - - ${opencodeConfig}"
    "L+ ${cfgDir}/agents/maintenance.md - - - - ${./opencode/agents/maintenance.md}"
    "L+ ${cfgDir}/agents/readonly.md - - - - ${./opencode/agents/readonly.md}"
    "d /home/serveragent/bin 0755 serveragent opencode -"
    "d /home/serveragent/reports 0750 serveragent opencode -"
    "d /home/serveragent/reports/weekly 0750 serveragent opencode -"
    "d /home/serveragent/reports/weekly/archive 0750 serveragent opencode -"
    "L+ /home/serveragent/bin/opencode-weekly.sh - - - - ${weeklyScript}/bin/opencode-weekly"
  ];

  systemd.services.opencode-password = {
    description = "Generate the opencode server password";
    before = [ "opencode.service" ];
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
      install -d -m 0750 -o root -g opencode /etc/opencode
      if [ ! -s /etc/opencode/env ]; then
        ( umask 027; printf 'OPENCODE_SERVER_PASSWORD=%s\n' "$(openssl rand -hex 24)" > /etc/opencode/env )
      fi
      chown root:opencode /etc/opencode/env
      chmod 0640 /etc/opencode/env
    '';
  };

  systemd.services.opencode = {
    description = "opencode serve (HTTP API)";
    wantedBy = [ "multi-user.target" ];
    after = [
      "network.target"
      "opencode-password.service"
    ];
    requires = [ "opencode-password.service" ];
    serviceConfig = {
      Type = "simple";
      User = "serveragent";
      WorkingDirectory = "/home/serveragent";
      Environment = [ "PATH=/run/wrappers/bin:/run/current-system/sw/bin" ];
      EnvironmentFile = "/etc/opencode/env";
      ExecStart = "${lib.getExe pkgs.opencode} serve --hostname 127.0.0.1 --port 4096";
      Restart = "on-failure";
      RestartSec = "5s";
      SupplementaryGroups = [ "systemd-journal" ];
    };
  };

  systemd.services.opencode-weekly = {
    description = "OpenCode weekly read-only report";
    after = [
      "network-online.target"
      "opencode.service"
    ];
    wants = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      User = "serveragent";
      WorkingDirectory = "/home/serveragent";
      ExecStart = "${weeklyScript}/bin/opencode-weekly";
      TimeoutStartSec = "4h";
      Nice = 10;
      IOSchedulingClass = "idle";
      RuntimeDirectory = "opencode";
      RuntimeDirectoryMode = "0700";
      Environment = [
        "HOME=/home/serveragent"
        "XDG_CONFIG_HOME=/home/serveragent/.config"
        "XDG_DATA_HOME=/home/serveragent/.local/share"
        "XDG_CACHE_HOME=/home/serveragent/.cache"
        "XDG_STATE_HOME=/home/serveragent/.local/state"
        "XDG_RUNTIME_DIR=/run/opencode"
        "CLEANUP_MODE=report"
        "SESSION_CLEANUP=delete"
        "STALE_SESSION_DAYS=60"
        "STALE_TMP_DAYS=7"
        "STALE_REPORT_DAYS=180"
      ];
      SupplementaryGroups = [ "systemd-journal" ];
    };
  };

  systemd.timers.opencode-weekly = {
    description = "Weekly OpenCode report";
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "Fri 17:00";
      Persistent = true;
      RandomizedDelaySec = "5min";
    };
  };
}
