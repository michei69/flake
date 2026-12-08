{
  description = "homelab server";

  inputs = {
    # Stable release, pinned to 26.11 (2026-12-03). Nothing here follows
    # nixos-unstable except the kernel flake's own private pin, which is how it
    # keeps patches and kernel version in sync.
    nixpkgs.url = "github:NixOS/nixpkgs/release-26.11";

    # CachyOS kernel builds. Do NOT add
    #   nixpkgs.follows = "nixpkgs"
    # here: the flake pins nixpkgs itself so its patches match the kernel
    # version, and its cache is built against that exact revision.
    nix-cachyos-kernel.url = "github:xddxdd/nix-cachyos-kernel/release";

    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { self, nixpkgs, nix-cachyos-kernel, ... }@inputs:
    let
      system = "x86_64-linux";
    in
    {
      nixosConfigurations.homelab = nixpkgs.lib.nixosSystem {
        inherit system;
        specialArgs = { inherit inputs; };
        modules = [ ./hosts/homelab ];
      };

      formatter.${system} = nixpkgs.legacyPackages.${system}.nixfmt-rfc-style;

      # Quadlet files are only parsed by the systemd generator at boot, so a
      # typo in one would otherwise ship silently. Run podman's own generator
      # over them; it exits non-zero on unknown keys, bad values and missing
      # units. Warnings about unqualified image names are expected here.
      checks.${system}.quadlets =
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        pkgs.runCommand "quadlet-check" { } ''
          mkdir units
          cp ${./containers}/*.container ${./containers}/*.network units/
          QUADLET_UNIT_DIRS=$PWD/units \
            ${pkgs.podman}/lib/systemd/system-generators/podman-system-generator \
            --dryrun > /dev/null
          touch $out
        '';
    };
}
