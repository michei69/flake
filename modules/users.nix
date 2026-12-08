{ config, pkgs, lib, ... }:
{
  users.mutableUsers = true;

  users.users.miki = {
    isNormalUser = true;
    description = "miki";
    uid = 1000;
    initialPassword = "";
    extraGroups = [ "wheel" "podman" "networkmanager" "media" "opencode" ];
    shell = pkgs.fish;          # CachyOS fish config, see modules/fish-miki.nix
  };

  users.users.serveragent = {
    isNormalUser = true;
    description = "automation / opencode agent";
    uid = 1001;
    extraGroups = [ "wheel" "podman" "media" "opencode" ];
    shell = pkgs.bashInteractive;
    linger = true;
  };

  users.users.svc-podman = {
    isNormalUser = true;
    description = "rootless podman service account";
    uid = 1002;
    group = "media";
    home = "/srv/podman/home";
    homeMode = "0750";
    createHome = true;
    extraGroups = [ "render" ];
    shell = pkgs.bashInteractive;
    linger = true;
    # 65536 UIDs is what podman expects for a comfortable rootless range.
    subUidRanges = [{ startUid = 524288; count = 65536; }];
    subGidRanges = [{ startGid = 524288; count = 65536; }];
  };

  users.groups.media = { gid = 3000; };
  users.groups.render = { };
  users.groups.opencode = { gid = 3001; };

  # Passwordless sudo for the automation account only. Everything else keeps
  # sudo's normal password prompt.
  security.sudo.wheelNeedsPassword = true;
  security.sudo.extraRules = [
    {
      users = [ "serveragent" ];
      commands = [
        { command = "ALL"; options = [ "NOPASSWD" ]; }
      ];
    }
  ];

  services.openssh = {
    enable = true;
    openFirewall = true;
    ports = [ 621 ];
    settings = {
      PasswordAuthentication = true;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      X11Forwarding = false;
      AllowUsers = [ "miki" ];
    };
  };

  services.fail2ban = {
    enable = true;
    maxretry = 5;
    bantime = "1h";
  };

  environment.systemPackages = with pkgs; [
    git
    fastfetch
    bashInteractive
    btop
    rsync
    curl
    jq
    sbctl
  ];

  programs.bash.enable = true;
}
