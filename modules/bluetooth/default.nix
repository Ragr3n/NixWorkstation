# Bluetooth, managed with bluetui: pair, trust and connect devices from a TTY.
{ config, lib, pkgs, ... }:

{
  options.workstation = {
    bluetooth.enable = lib.mkEnableOption "Bluetooth, managed with bluetui";
  };

  config = lib.mkIf config.workstation.bluetooth.enable {
    hardware.bluetooth.enable = true;
    environment.systemPackages = [ pkgs.bluetui ];
  };
}
