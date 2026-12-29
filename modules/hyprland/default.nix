# Hyprland. Log in on the TTY and run `start-hyprland`.
{ config, lib, ... }:

{
  # Home Manager side; does nothing until turned on below
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    hyprland.enable = lib.mkEnableOption "Hyprland and Quickshell";
  };

  config = lib.mkIf config.workstation.hyprland.enable {
    programs.hyprland.enable = true;
    hardware.graphics.enable = true;

    # Keyring for apps such as VS Code, unlocked at login
    services.gnome.gnome-keyring.enable = true;

    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
    };

    workstation = {
      foot.enable = lib.mkDefault true;
      tmux.enable = lib.mkDefault true;
    };

    home-manager.sharedModules = [ {
      workstation = {
        hyprland.enable = lib.mkDefault true;
        colors.enable = lib.mkDefault true;
      };
    } ];
  };
}
