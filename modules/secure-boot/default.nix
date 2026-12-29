# Secure Boot with Lanzaboote. See "Secure Boot" in README.md for enrolling the keys.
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
      # Microsoft's keys too, which firmware may be signed with
      autoEnrollKeys.enable = true;
    };

    # Lanzaboote replaces systemd-boot but reads these
    boot.loader.systemd-boot = {
      editor = false; # else anyone at the keyboard can edit the kernel command line
      configurationLimit = 10;
    };

    environment.systemPackages = [ pkgs.sbctl ];
  };
}
