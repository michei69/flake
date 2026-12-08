{ config, lib, pkgs, ... }:
{
  boot.loader.efi.canTouchEfiVariables = true;
  boot.loader.efi.efiSysMountPoint = "/boot";
  boot.loader.timeout = 3;

  boot.loader.limine = {
    enable = true;
    efiSupport = true;
    efiInstallAsRemovable = false;
    enableEditor = false;

    # Every generation keeps a kernel + initrd on the ESP. 5 is ~600 MiB;
    maxGenerations = 5;

    secureBoot = {
      enable = true;

      # Generate /var/lib/sbctl keys on the first install if they are missing.
      autoGenerateKeys = true;

      # Enrolling writes PK/KEK/db and needs the firmware in Setup Mode, i.e. a
      # physical-console decision. Done once by hand with
      #   sbctl enroll-keys --microsoft
      autoEnrollKeys.enable = false;

      signAdditionalFiles.enable = true;
    };
  };

  # --- zswap instead of a swap partition ---------------------------------
  # zswap needs a real backing swap device; the assertion in the module
  # rejects it without one, and rejects it alongside zram.
  boot.zswap = {
    enable = true;
    compressor = "zstd";
    zpool = "zsmalloc";            # hardwired on >= 6.18, listed for clarity
    maxPoolPercent = 25;           # of RAM, compressed pool cap
    acceptThresholdPercent = 90;
    shrinkerEnabled = true;        # off by default in the kernel, useful on a server
  };

  zramSwap.enable = false;

  swapDevices = [
    {
      # Created at boot; on btrfs swap.nix uses `btrfs filesystem mkswapfile`
      # so the nocow/mkswap dance is handled.
      device = "/var/lib/swapfile";
      size = 8192; # MiB
    }
  ];

  # Swap early rather than OOM-killing podman, and let zswap actually do its job.
  boot.kernel.sysctl."vm.swappiness" = 100;

  # --- btrfs housekeeping ------------------------------------------------
  services.fstrim.enable = true;
  services.btrfs.autoScrub = {
    enable = true;
    interval = "monthly";
    fileSystems = [ "/" ];
  };
}
