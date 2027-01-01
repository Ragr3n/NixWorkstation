# Moonlight, the game stream client. `moonlight` opens a window in a desktop, and runs full screen
# in gamescope from a TTY, where Ctrl+Alt+F<n> still switches TTYs.
{ config, lib, pkgs, ... }:

let
  moonlight = pkgs.writeShellApplication {
    name = "moonlight";
    runtimeInputs = [ pkgs.gamescope ];
    text = ''
      if [ -n "''${WAYLAND_DISPLAY:-}''${DISPLAY:-}" ]; then
        exec ${lib.getExe pkgs.moonlight-qt} "$@"
      fi
      # -O: any external screen (*) before the laptop's (eDP-1). --force-windows-fullscreen: Moonlight's
      # window fills the screen, rather than being scaled with black bars.
      exec gamescope --backend drm -O '*,eDP-1' --force-windows-fullscreen -- ${lib.getExe pkgs.moonlight-qt} "$@"
    '';
  };
in
{
  options.workstation = {
    moonlight.enable = lib.mkEnableOption "Moonlight, the game stream client, which also runs from a TTY";
  };

  config = lib.mkIf config.workstation.moonlight.enable {
    # The wrapper wins over moonlight-qt's own `moonlight`; moonlight-qt adds the menu entry and icon
    environment.systemPackages = [ (lib.hiPrio moonlight) pkgs.moonlight-qt ];
    hardware.graphics.enable = true;
  };
}
