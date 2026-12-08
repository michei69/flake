{ config, lib, pkgs, ... }:
let
  cachyosFishConfig = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "cachyos-fish-config";
    version = "16";

    src = pkgs.fetchFromGitHub {
      owner = "CachyOS";
      repo = "cachyos-fish-config";
      rev = "cc78c7f7a8a7a623aaaa9283994b64ce4fc50d6a";   # tag v16
      hash = "sha256-DIXlxtb5SwpxGTahAXFYKuhIic1TqvnURYAkYadKX9Q=";
    };

    dontBuild = true;

    installPhase = ''
      runHook preInstall

      install -Dm644 cachyos-config.fish $out/share/cachyos-fish-config/cachyos-config.fish
      install -Dm644 conf.d/done.fish     $out/share/cachyos-fish-config/conf.d/done.fish
      install -Dm644 config.fish          $out/share/cachyos-fish-config/config.fish

      # The only Arch-ism that has to change: both files source each other by
      # absolute /usr/share path.
      substituteInPlace $out/share/cachyos-fish-config/config.fish \
        $out/share/cachyos-fish-config/cachyos-config.fish \
        --replace-fail /usr/share/cachyos-fish-config $out/share/cachyos-fish-config

      runHook postInstall
    '';

    meta = {
      description = "Fish configuration of CachyOS";
      homepage = "https://github.com/CachyOS/cachyos-fish-config";
      license = lib.licenses.mit;
      platforms = lib.platforms.all;
    };
  });
in
{
  programs.fish = {
    enable = true;   # adds fish to /etc/shells and to environment.systemPackages

    # /etc/fish/config.fish is sourced before ~/.config/fish/config.fish, so a
    # hand-written user config still wins.
    interactiveShellInit = ''
      if test (id -un) = miki
        source ${cachyosFishConfig}/share/cachyos-fish-config/cachyos-config.fish
      end
    '';
  };

  environment.systemPackages = with pkgs; [
    cachyosFishConfig
    fishPlugins.pure        # the actual prompt (CachyOS: fish-pure-prompt)
    fishPlugins.autopair    # CachyOS: fish-autopair

    # what the config shells out to
    eza                     # ls/la/ll/lt/l. aliases
    bat                     # MANPAGER
    fastfetch               # fish_greeting
    fzf
    tealdeer                # tldr
    hwinfo                  # hw alias
    netcat                  # tb alias (termbin)
    util-linux              # col, used by MANPAGER
    jq                      # done + general use
  ];
}
