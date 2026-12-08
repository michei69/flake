{ config, lib, pkgs, ... }:
let
  flakeRef = "path:/etc/nixos";
in
{
  nix.settings = {
    experimental-features = [ "nix-command" "flakes" ];
    auto-optimise-store = true;
    trusted-users = [ "root" ];
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  nix.optimise.automatic = true;

  system.autoUpgrade = {
    enable = true;
    flake = flakeRef;
    # Do NOT set `flags`: the module assigns them unconditionally and a second
    # definition of this non-merging option is an eval conflict.
    # `upgrade = false` silences the "has no effect for flake-based systems"
    # warning from nixos-rebuild-ng.
    upgrade = false;
    operation = "switch";
    dates = "04:00";
    randomizedDelaySec = "45min";
    allowReboot = true;
    rebootWindow = {
      lower = "04:00";
      upper = "05:30";
    };
  };

  # Weekly lock bump, so the nightly rebuild actually moves nixpkgs.
  systemd.services.nixos-flake-update = {
    description = "Bump this flake's inputs";
    path = [ config.nix.package pkgs.gitMinimal ];
    serviceConfig = {
      Type = "oneshot";
      WorkingDirectory = "/etc/nixos";
    };
    script = ''
      set -eu
      [ -e flake.nix ] || { echo "no flake at /etc/nixos, nothing to do"; exit 0; }
      nix flake update --flake /etc/nixos
      if [ -d .git ]; then
        git add flake.lock
        if ! git diff --cached --quiet; then
          git -c user.name="nixos-flake-update" -c user.email="root@homelab" \
            commit -m "chore: bump flake inputs"
          if [ -n "$(git remote)" ]; then
            git push || echo "warning: git push failed" >&2
          fi
        fi
      fi
    '';
  };

  systemd.timers.nixos-flake-update = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "Sun 03:00";
      Persistent = true;
      RandomizedDelaySec = "30min";
    };
  };

  # journald.extraConfig was removed in 26.11; settings.Journal is the
  # replacement and is type-checked.
  services.journald.settings.Journal = {
    SystemMaxUse = "1G";
    MaxRetentionSec = "2week";
  };
}
