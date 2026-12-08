{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/nvme0n1";
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          type = "EF00";
          size = "2G";
          content = {
            type = "filesystem";
            format = "vfat";
            mountpoint = "/boot";
            mountOptions = [ "umask=0077" ];
          };
        };
        root = {
          size = "100%";
          content = {
            type = "btrfs";
            extraArgs = [ "-f" ];
            subvolumes = {
              "@" = {
                mountpoint = "/";
                mountOptions = [ "compress=zstd:3" "noatime" "ssd" ];
              };
              "@home" = {
                mountpoint = "/home";
                mountOptions = [ "compress=zstd:3" "noatime" "ssd" ];
              };
              "@nix" = {
                mountpoint = "/nix";
                mountOptions = [ "compress=zstd:1" "noatime" "ssd" ];
              };
              "@var" = {
                mountpoint = "/var";
                mountOptions = [ "compress=zstd:1" "noatime" "ssd" ];
              };
              "@srv" = {
                mountpoint = "/srv";
                mountOptions = [ "compress=zstd:3" "noatime" "ssd" ];
              };
            };
          };
        };
      };
    };
  };
}
