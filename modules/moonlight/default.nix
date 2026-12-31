# Moonlight, the game stream client. `moonlight` opens a window in a desktop, and runs full screen
# in cage from a TTY, where Ctrl+Alt+F<n> still switches TTYs.
{ config, lib, pkgs, ... }:

let
  moonlight = pkgs.writeShellApplication {
    name = "moonlight";
    runtimeInputs = [ pkgs.cage ];
    text = ''
      if [ -n "''${WAYLAND_DISPLAY:-}''${DISPLAY:-}" ]; then
        exec ${lib.getExe pkgs.moonlight-qt} "$@"
      fi
      exec cage -s -- ${lib.getExe pkgs.moonlight-qt} "$@"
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
