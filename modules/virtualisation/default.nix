# KVM VMs through libvirt: workstation.virtualisation.vms, made with `n-bootstrap-vm <name>`.
{ config, lib, pkgs, ... }:

let
  # vm <name>             one VM full screen, from a TTY or a desktop
  # vm list               every VM and whether it runs
  # vm stop [-f] <name>   shut a VM down; -f pulls the plug
  vm = pkgs.symlinkJoin {
    name = "vm";
    meta.mainProgram = "vm";
    paths = [
      (pkgs.writeShellApplication {
        name = "vm";
        runtimeInputs = [ config.virtualisation.libvirtd.package pkgs.cage pkgs.virt-viewer ];
        text = ''
          export LIBVIRT_DEFAULT_URI=qemu:///system LC_ALL=C
          usage="usage: vm <name> | vm list | vm stop [-f] <name>"
          case ''${1:-} in
            -h | --help) echo "$usage" ;;
            "")
              echo "$usage" >&2
              virsh list --all
              exit 1 ;;
            list)
              [ $# -eq 1 ] || { echo "$usage" >&2; exit 1; }
              exec virsh list --all ;;
            stop)
              if [ "''${2:-}" = -f ] && [ $# -eq 3 ]; then
                exec virsh destroy "$3"
              fi
              [ $# -eq 2 ] || { echo "$usage" >&2; exit 1; }
              exec virsh shutdown "$2" ;;
            *)
              [ $# -eq 1 ] || { echo "$usage" >&2; exit 1; }
              if [ "$(virsh domstate "$1")" = "shut off" ]; then
                virsh start "$1"
              fi
              # --attach: libvirt VMs only show their display through libvirt.
              # -s: Ctrl+Alt+F<n> switches the host's TTY instead of reaching the VM.
              exec cage -s -- virt-viewer --attach --full-screen --wait "$1" ;;
          esac
        '';
      })
      # vm <Tab>: list, stop and every VM; vm stop <Tab>: the running ones
      (pkgs.writeTextDir "share/bash-completion/completions/vm" ''
        _vm() {
          local cur=''${COMP_WORDS[COMP_CWORD]} words
          if [ "$COMP_CWORD" -eq 1 ]; then
            words="list stop $(virsh -c qemu:///system list --all --name 2>/dev/null)"
          elif [ "''${COMP_WORDS[1]}" = stop ] && { [ "$COMP_CWORD" -eq 2 ] || { [ "$COMP_CWORD" -eq 3 ] && [ "''${COMP_WORDS[2]}" = -f ]; }; }; then
            words="$(virsh -c qemu:///system list --name 2>/dev/null)"
            [ "$COMP_CWORD" -eq 3 ] || words="-f $words"
          fi
          mapfile -t COMPREPLY < <(compgen -W "''${words:-}" -- "$cur")
        }
        complete -F _vm vm
      '')
    ];
  };
in
{
  options.workstation = {
    virtualisation = {
      enable = lib.mkEnableOption "libvirt and virt-manager";

      vms = lib.mkOption {
        type = lib.types.attrsOf (lib.types.submodule {
          options = {
            memory = lib.mkOption {
              type = lib.types.ints.positive;
              default = 4096;
              description = "Memory, in MiB.";
            };
            cores = lib.mkOption {
              type = lib.types.ints.positive;
              default = 2;
              description = "Virtual CPUs.";
            };
            diskSize = lib.mkOption {
              type = lib.types.ints.positive;
              default = 32;
              description = "Size of the VM's disk, in GiB.";
            };
            gl = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "3D acceleration through the host's GPU, which Hyprland needs. A little less isolated.";
            };
            secureBoot = lib.mkOption {
              type = lib.types.bool;
              default = false;
              description = "UEFI Secure Boot with Microsoft's keys, which Windows 11 needs; NixOS VMs boot without it.";
            };
            iso = lib.mkOption {
              type = lib.types.nullOr lib.types.str;
              default = null;
              example = "/var/lib/libvirt/images/Win11.iso";
              description = "ISO to install from by hand. Null: the VM is hosts/<name>, which installs itself.";
            };
            extraIsos = lib.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              example = [ "/var/lib/libvirt/images/virtio-win.iso" ];
              description = "More CD-ROMs, such as the virtio-win drivers.";
            };
            osVariant = lib.mkOption {
              type = lib.types.str;
              default = "nixos-unstable";
              example = "win11";
              description = "libosinfo name of the system, which picks virt-install's defaults.";
            };
          };
        });
        default = { };
        description = ''
          VMs `n-bootstrap-vm <name>` makes on this machine. Settings apply only when the VM is made.
        '';
      };
    };
  };

  config = lib.mkMerge [
    {
      # This host's unattended installer, for `n-bootstrap-vm` on the machine that runs it
      system.build.vmInstaller =
        (pkgs.nixos (import ./installer.nix { inherit config; })).config.system.build.isoImage;
    }

    (lib.mkIf config.workstation.virtualisation.enable {
      assertions = lib.mapAttrsToList (name: vm: {
        assertion = vm.iso != null || builtins.pathExists (../../hosts + "/${name}");
        message = "workstation.virtualisation.vms.${name}: set iso, or add hosts/${name} for a NixOS VM.";
      }) config.workstation.virtualisation.vms;

      virtualisation.libvirtd = {
        enable = true;
        onBoot = "ignore"; # only start VMs marked autostart
        onShutdown = "shutdown";
        qemu = {
          package = pkgs.qemu_kvm;
          runAsRoot = false;
          swtpm.enable = true; # virtual TPM, required by Windows 11
        };
      };
      virtualisation.spiceUSBRedirection.enable = true;

      # NixOS installs libvirt's default network but never starts it.
      systemd.services.libvirt-default-network = {
        description = "libvirt's default NAT network";
        requires = [ "libvirtd.service" ];
        after = [ "libvirtd.service" ];
        wantedBy = [ "multi-user.target" ];
        path = [ config.virtualisation.libvirtd.package ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
        };
        script = ''
          virsh -c qemu:///system net-list --name | grep -qx default ||
            virsh -c qemu:///system net-start default
        '';
      };

      programs.virt-manager.enable = true;
      environment.systemPackages = [ vm pkgs.virt-viewer ];
      users.users = lib.mapAttrs (_: user: {
        extraGroups = lib.optionals user.admin [ "libvirtd" ];
      }) config.workstation.users;

      # Copy-on-write makes VM disks slow on btrfs
      systemd.tmpfiles.rules = [
        "d /var/lib/libvirt/images 0711 root root -"
        "h /var/lib/libvirt/images - - - - +C"
      ];
    })
  ];
}
