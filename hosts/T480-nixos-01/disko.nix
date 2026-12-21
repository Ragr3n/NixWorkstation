# ESP + btrfs. Not encrypted: the disk image is on the T480's encrypted disk.
# Installing WIPES this disk.
let
  subvolume = mountpoint: {
    inherit mountpoint;
    mountOptions = [ "compress=zstd" "noatime" ];
  };
in
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/vda"; # the VM's virtio disk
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
