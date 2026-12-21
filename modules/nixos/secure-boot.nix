# Secure Boot with Lanzaboote, which signs the kernel and boot loader.
#
# The first boot creates the keys and puts them on the ESP. Once the firmware is
# in Setup Mode, the next boot enrolls them. See "Secure Boot" in README.md.
{ config, lib, pkgs, ... }:

{
  options.workstation = {
    secure-boot.enable = lib.mkEnableOption "Secure Boot";
  };

  config = lib.mkIf config.workstation.secure-boot.enable {
    boot.lanzaboote = {
      enable = true;
      pkiBundle = "/var/lib/sbctl";
      autoGenerateKeys.enable = true;
      # Also enrolls Microsoft's keys, which device firmware may be signed with.
      autoEnrollKeys.enable = true;
    };

    # Lanzaboote takes the place of systemd-boot but reads these two settings.
    boot.loader.systemd-boot = {
      editor = false; # otherwise anyone at the keyboard can edit the kernel command line
      configurationLimit = 10;
    };

    environment.systemPackages = [ pkgs.sbctl ];
  };
}
