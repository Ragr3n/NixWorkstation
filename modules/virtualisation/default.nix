# KVM VMs through libvirt; make them in virt-manager.
{ config, lib, pkgs, ... }:

let
  # `vm <name>`: one VM full screen from a TTY
  vm = pkgs.writeShellApplication {
    name = "vm";
    runtimeInputs = [ config.virtualisation.libvirtd.package pkgs.cage pkgs.virt-viewer ];
    text = ''
      export LIBVIRT_DEFAULT_URI=qemu:///system LC_ALL=C
      if [ $# -ne 1 ]; then
        echo "usage: vm <name>"
        virsh list --all
        exit 1
      fi
      state=$(virsh domstate "$1")
      if [ "$state" = "shut off" ]; then
        virsh start "$1"
      fi
      # --attach: virt-manager's VMs only show their display through libvirt.
      # -s: Ctrl+Alt+F<n> switches the host's TTY instead of reaching the VM.
      exec cage -s -- virt-viewer --attach --full-screen --wait "$1"
    '';
  };
in
{
  options.workstation = {
    virtualisation.enable = lib.mkEnableOption "libvirt and virt-manager";
  };

  config = lib.mkIf config.workstation.virtualisation.enable {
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
  };
}
