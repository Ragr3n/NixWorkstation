# ESP + LUKS2 holding btrfs. Installing WIPES this disk.
let
  subvolume = mountpoint: {
    inherit mountpoint;
    mountOptions = [ "compress=zstd" "noatime" ];
  };
in
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/disk/by-id/nvme-INTEL_SSDPEKKF256G8L_BTHH83543NDG256B";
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
        luks = {
          size = "100%";
          content = {
            type = "luks";
            name = "cryptroot";
            # No key file, so disko asks for the passphrase.
            settings.allowDiscards = true; # TRIM; reveals which blocks are unused
            content = {
              type = "btrfs";
              extraArgs = [ "-f" ];
              subvolumes = {
                "@root" = subvolume "/";
                "@nix" = subvolume "/nix";
                "@home" = subvolume "/home";
                "@libvirt" = subvolume "/var/lib/libvirt";
                "@swap" = {
                  mountpoint = "/swap";
                  swap.swapfile.size = "8G";
                };
              };
            };
          };
        };
      };
    };
  };
}
