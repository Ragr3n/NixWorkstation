# A VM on a Proxmox VE cluster, made with nixmoxer from proxmox-nixos.
# `nix run .#nixmoxer -- <host>` creates the VM through the Proxmox API from
# virtualisation.proxmox, and boots it from an installer ISO built from the
# host's own config. The installer wipes the disk with the host's disko.nix,
# installs, and reboots into the new system. See README.md.
#
# virtualisation.proxmox only applies when the VM is made; changing it later
# does nothing to the VM. Update the system with `nix run .#deploy -- <host>`.
{ config, lib, inputs, ... }:

let
  cfg = config.workstation.proxmox-guest;
in
{
  # Only options until a host enables this; virtualisation.proxmox.* lists them.
  imports = [ inputs.proxmox-nixos.nixosModules.declarative-vms ];

  options.workstation.proxmox-guest = {
    enable = lib.mkEnableOption "a VM on a Proxmox VE cluster, installed by nixmoxer";

    cluster = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[A-Za-z0-9_.-]+");
      default = null;
      example = "home";
      description = ''
        Which cluster in the "proxmox" section of secrets/people.json
        `nix run .#nixmoxer` makes the VM on. Null: the only one there.
      '';
    };

    storage = lib.mkOption {
      type = lib.types.str;
      default = "local-lvm";
      description = "Proxmox storage for the VM's disk and EFI variables.";
    };

    diskSize = lib.mkOption {
      type = lib.types.ints.positive;
      default = 32;
      description = "Size of the VM's disk, in GiB.";
    };

    bridge = lib.mkOption {
      type = lib.types.str;
      default = "vmbr0";
      description = "Proxmox network bridge the VM's network card is on.";
    };

    vlan = lib.mkOption {
      type = lib.types.nullOr (lib.types.ints.between 1 4094);
      default = null;
      description = "VLAN tag for the VM's network card, or null for none.";
    };
  };

  config = lib.mkIf cfg.enable {
    virtualisation.proxmox = {
      autoInstall = true;
      onboot = true; # start with the node

      # UEFI, so the host boots like the others, with systemd-boot. No Microsoft
      # Secure Boot keys enrolled.
      bios = "ovmf";
      efidisk0.file = "${cfg.storage}:1";

      # One disk, /dev/sda in the guest. While it's empty, the VM falls through
      # to the installer ISO (ide2); once installed, it boots from the disk.
      scsi = [ { file = "${cfg.storage}:${toString cfg.diskSize}"; discard = "on"; } ];
      # One string: nixmoxer joins list items with "," but Proxmox wants ";".
      boot.order = [ "scsi0;ide2" ];

      net = [
        {
          model = "virtio";
          inherit (cfg) bridge;
          tag = cfg.vlan;
        }
      ];

      # Lets Proxmox shut the VM down cleanly and show its IP address.
      agent.enabled = true;
    };

    services.qemuGuest.enable = true;
  };
}
