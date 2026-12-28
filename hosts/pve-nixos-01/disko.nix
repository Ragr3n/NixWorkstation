# ESP + btrfs on the VM's one disk. Not encrypted: it has to boot unattended,
# and the disk lives on the Proxmox cluster's storage. nixmoxer's installer
# WIPES this disk.
let
  subvolume = mountpoint: {
    inherit mountpoint;
    mountOptions = [ "compress=zstd" "noatime" ];
  };
in
{
  disko.devices.disk.main = {
    type = "disk";
    device = "/dev/sda"; # scsi0 (modules/nixos/proxmox-guest.nix)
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
