# ESP + btrfs, unencrypted so it boots unattended. nixmoxer's installer WIPES it.
let
  subvolume = mountpoint: {
    inherit mountpoint;
    mountOptions = [ "compress=zstd" "noatime" ];
  };
in
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/sda"; # scsi0 (modules/proxmox-guest)
    content = {
      type = "gpt";
      partitions = {
        ESP = {
          size = "1G";
          type = "EF00";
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
              "@root" = subvolume "/";
              "@nix" = subvolume "/nix";
              "@home" = subvolume "/home";
            };
          };
        };
      };
    };
  };
}
