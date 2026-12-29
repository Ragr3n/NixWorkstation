{ config, lib, pkgs, ... }:

{
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    minimal-desktop.enable = lib.mkEnableOption "sway, started from the TTY";
  };

  config = lib.mkIf config.workstation.minimal-desktop.enable {
    programs.sway = {
      enable = true;
      extraPackages = [ pkgs.swayidle pkgs.swaylock ];
    };

    environment.etc."sway/config".text = ''
      set $mod Mod4
      set $lock swaylock -f -c 000000

      input type:keyboard xkb_layout se
      output * bg #1e1e2e solid_color
      default_border pixel 2
      floating_modifier $mod

      bindsym $mod+Return exec foot tmux-session
      bindsym $mod+v exec virt-manager
      bindsym $mod+l exec $lock
      bindsym $mod+q kill
      bindsym $mod+f fullscreen
      bindsym $mod+Shift+e exit

      bindsym $mod+Left focus left
      bindsym $mod+Right focus right
      bindsym $mod+Up focus up
      bindsym $mod+Down focus down
      ${lib.concatMapStringsSep "\n" (n: ''
        bindsym $mod+${n} workspace ${n}
        bindsym $mod+Shift+${n} move container to workspace ${n}
      '') [ "1" "2" "3" "4" "5" ]}
      # Lock after 10 minutes idle and before sleep
      exec swayidle -w timeout 600 '$lock' before-sleep '$lock'

      # The theme's background, over the one above
      include ~/.config/sway/theme
      include /etc/sway/config.d/*
    '';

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
  };
}
