# wiremix, a mixer for the terminal, and HDMI as the preferred sound output. Needs PipeWire,
# which the desktop modules turn on.
{ config, lib, pkgs, ... }:

{
  options.workstation = {
    audio.enable = lib.mkEnableOption "wiremix, and HDMI as the preferred sound output";
  };

  config = lib.mkIf config.workstation.audio.enable {
    environment.systemPackages = [ pkgs.wiremix ];

    # WirePlumber makes the highest-priority output that's plugged in the default: built-in ~1000,
    # HDMI ~750. One picked with `wpctl set-default` still wins while it's plugged in.
    services.pipewire.wireplumber.extraConfig."51-prefer-hdmi" = {
      "monitor.alsa.rules" = [
        {
          matches = [ { "node.name" = "~alsa_output\\..*(hdmi|HDMI).*"; } ];
          actions.update-props = {
            "priority.driver" = 2000;
            "priority.session" = 2000;
          };
        }
      ];
    };
  };
}
