{ config, lib, ... }:

{
  # Import home manager module in same folder
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation.firefox = {
    enable = lib.mkEnableOption "Firefox";
  };

  config = lib.mkIf config.workstation.firefox.enable {
    home-manager.sharedModules = [ { workstation.firefox.enable = lib.mkDefault true; } ];
  };
}
