{ lib, pkgs, inputs, ... }:
let
  variant = "latest";   # latest | latest-lto | bore | bore-lto | lts | lts-lto
  microarch = "x86_64-v3";
in
{
  nixpkgs.overlays = [ inputs.nix-cachyos-kernel.overlays.pinned ];

  boot.kernelPackages =
    pkgs.cachyosKernels."linuxPackages-cachyos-${variant}-${microarch}";

  # The lantian Attic cache, declared explicitly: nixConfig from a flake is
  # ignored unless accept-flake-config is on, and this system does not want to
  # depend on that.
  nix.settings = {
    extra-substituters = [ "https://cache.lantian.pub/lantian" ];
    extra-trusted-public-keys = [
      "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ="
    ];
  };

  # The CachyOS image is unsigned; boot.loader.limine.secureBoot signs and
  # hashes the copy it puts on the ESP. Keep module packages coming from
  # config.boot.kernelPackages, never pkgs.linuxPackages, or the versions drift.

  # CachyOS ships MODULE_SIG=y but not FORCE, so out-of-tree modules still load
  # outside lockdown. Nothing to do unless you enable lockdown.
  assertions = [
    {
      assertion = pkgs.stdenv.hostPlatform.isx86_64;
      message = "nix-cachyos-kernel only provides x86_64-linux kernels.";
    }
  ];
}
