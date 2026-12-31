# ThinkPad T480: a minimal host for VMs.
{ modulesPath, pkgs, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    ./disko.nix
  ];

  workstation = {
    users.robin.admin = true;

    secure-boot.enable = true;
    hardening.enable = true;
    virtualisation = {
      enable = true;
      # Made with `n-bootstrap-vm <name>`; settings apply only when a VM is made
      vms = {
        T480-nixos-01 = {
          memory = 12288;
          cores = 4;
          diskSize = 120;
          gl = true; # Hyprland needs it
        };
        # Moonlight only
        T480-nixos-02 = {
          memory = 4096;
          cores = 4; # the stream is decoded on the CPU
          diskSize = 20;
          gl = true;
        };
      };
    };
    minimal-desktop.enable = true;
    secrets.enable = true;
    commit-checks.enable = true;
    theme.enable = true;
    ghostty.enable = true;
    starship.enable = true;
    moonlight.enable = true;
    bluetooth.enable = true;
    audio.enable = true;
  };

  nixpkgs.hostPlatform = "x86_64-linux";
  boot.initrd.availableKernelModules = [ "usb_storage" ];
  boot.kernelModules = [ "kvm-intel" ];
  boot.kernelParams = [ "intel_iommu=on" ];
  hardware.cpu.intel.updateMicrocode = true;
  hardware.graphics.extraPackages = [ pkgs.intel-media-driver ]; # VA-API video decoding, for Moonlight
  services.fwupd.enable = true;

  system.stateVersion = "26.11";
}
