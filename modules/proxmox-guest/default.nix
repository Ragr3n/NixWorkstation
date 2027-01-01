# A VM on a Proxmox cluster: See README.md on how to bootstrap and update.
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
        `n-bootstrap-vm` makes the VM on. Null: the only one there.
      '';
    };

    node = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "pve";
      description = "Proxmox node the VM is made on. Null: pass --node to `n-bootstrap-vm`.";
    };

    cores = lib.mkOption {
      type = lib.types.ints.positive;
      default = 2;
      description = "Number of CPU cores.";
    };

    memory = lib.mkOption {
      type = lib.types.ints.positive;
      default = 4096;
      description = "Memory, in MiB.";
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

    gpu = lib.mkOption {
      type = lib.types.nullOr (lib.types.strMatching "[A-Za-z0-9_-]+");
      default = null;
      example = "nvidia";
      description = ''
        A PCI resource mapping in Proxmox (Datacenter → Resource Mappings) to pass through as the
        VM's screen, in place of Proxmox's own. The API token needs Mapping.Use on it.
      '';
    };
  };

  # nixmoxer's own hostpci can't be used: it fails unless every one of its settings is set.
  # nixmoxer sends this string to the Proxmox API as it is.
  options.virtualisation.proxmox.hostpci0 = lib.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    internal = true;
  };

  config = lib.mkIf cfg.enable {
    virtualisation.proxmox = {
      inherit (cfg) node cores memory;
      autoInstall = true;
      onboot = true;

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

      # x-vga: the GPU is the VM's screen, so the installer and boot show on its monitor
      hostpci0 = lib.mkIf (cfg.gpu != null) "mapping=${cfg.gpu},x-vga=1";
    };

    services.qemuGuest.enable = true;
  };
}
