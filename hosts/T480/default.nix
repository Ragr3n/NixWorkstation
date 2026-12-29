# ThinkPad T480: a minimal host for VMs.
{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/installer/scan/not-detected.nix")
    ./disko.nix
  ];

  workstation = {
    users.robin.admin = true;

    secure-boot.enable = true;
    hardening.enable = true;
    virtualisation.enable = true;
    minimal-desktop.enable = true;
    secrets.enable = true;
    commit-checks.enable = true;
    theme.enable = true;
    ghostty.enable = true;
    starship.enable = true;
  };

  nixpkgs.hostPlatform = "x86_64-linux";
  boot.initrd.availableKernelModules = [ "usb_storage" ]; # the rest are NixOS defaults
  boot.kernelModules = [ "kvm-intel" ];
  # DMA protection; off by default on Intel
  boot.kernelParams = [ "intel_iommu=on" ];
  hardware.cpu.intel.updateMicrocode = true;
  services.fwupd.enable = true;

  # The release this host was installed with; never change it.
  system.stateVersion = "26.11";
}
