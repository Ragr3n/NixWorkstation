# Steam in gamescope on tty1, streamed by Sunshine to Moonlight. The repo owner is logged in
# straight to Steam; Sunshine's settings and pairing are at https://<host>:47990.
{ config, lib, pkgs, ... }:

let
  # Starts graphical-session.target, and with it Sunshine, for as long as Steam runs
  session = pkgs.writeShellScript "game-stream-session" ''
    systemctl --user start game-stream-session.target
    # gamescope's and Steam's output, in the journal: journalctl -t game-stream
    systemd-cat -t game-stream /run/current-system/sw/bin/steam-gamescope
    systemctl --user stop game-stream-session.target
  '';
in
{
  options.workstation = {
    game-stream.enable = lib.mkEnableOption "Steam in gamescope on tty1, streamed by Sunshine to Moonlight";
  };

  config = lib.mkIf config.workstation.game-stream.enable {
    workstation.unfreePackages = [ "steam" "steam-unwrapped" ];

    programs.steam = {
      enable = true;
      gamescopeSession = {
        enable = true;
        # --force-composition: without it, a full-screen game goes straight to the screen, and
        # Sunshine's capture flickers. --sdr-gamut-wideness 1: colours as the game draws them, not
        # fitted to the gamut the monitor reports, which Sunshine would capture too.
        args = [ "--force-composition" "--sdr-gamut-wideness" "1" ];
      };
    };

    # Logs in once at boot; when Steam exits, logging in on tty1 starts it again
    services.greetd = {
      enable = true;
      settings = {
        initial_session = {
          user = config.workstation.repoOwner;
          command = "${session}";
        };
        default_session.command = "${pkgs.greetd}/bin/agreety --cmd ${session}";
      };
    };

    systemd.user.targets.game-stream-session = {
      description = "Steam in gamescope";
      bindsTo = [ "graphical-session.target" ];
      wants = [ "graphical-session-pre.target" ];
      after = [ "graphical-session-pre.target" ];
    };

    services.sunshine = {
      enable = true;
      autoStart = true;
      capSysAdmin = true; # captures the screen through KMS
      openFirewall = true;
      # Its web UI refuses changes unless opened from one of these (or localhost); any port.
      # A host reached by IP address lists that too.
      settings.csrf_allowed_origins = lib.mkDefault "https://${config.networking.hostName}";
    };

    # Game sound, which Sunshine sends with the stream
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
    };
  };
}
