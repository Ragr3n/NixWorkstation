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
      autoEnrollKeys.enable = true;
    };

    boot.loader.systemd-boot = {
      editor = false;
      configurationLimit = 10;
    };

    environment.systemPackages = [ pkgs.sbctl ];
  };
}
