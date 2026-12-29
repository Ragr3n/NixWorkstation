# A VM on a Proxmox VE cluster: `n-nixmoxer <host>` makes it from virtualisation.proxmox and
# installs it from an ISO of the host's config; `n-deploy <host>` updates it. See README.md.
{ config, lib, inputs, ... }:

let
  cfg = config.workstation.proxmox-guest;
in
{
  imports = [ inputs.proxmox-nixos.nixosModules.declarative-vms ];

  options.workstation.proxmox-guest = {
    enable = lib.mkEnableOption "a VM on a Proxmox VE cluster, installed by nixmoxer";

    cluster = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[A-Za-z0-9_.-]+");
      default = null;
      example = "home";
      description = ''
        Which cluster in the "proxmox" section of secrets/people.json
        `n-nixmoxer` makes the VM on. Null: the only one there.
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

      # UEFI with systemd-boot, like the other hosts
      bios = "ovmf";
      efidisk0.file = "${cfg.storage}:1";

      # /dev/sda; while empty, the VM boots the installer ISO (ide2)
      scsi = [ { file = "${cfg.storage}:${toString cfg.diskSize}"; discard = "on"; } ];
      # One string: nixmoxer joins lists with "," but Proxmox wants ";"
      boot.order = [ "scsi0;ide2" ];

      net = [
        {
          model = "virtio";
          inherit (cfg) bridge;
          tag = cfg.vlan;
        }
      ];

      # Clean shutdown and IP address in Proxmox
      agent.enabled = true;
    };

    services.qemuGuest.enable = true;
  };
}
