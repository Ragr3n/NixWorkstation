# VM on the T480 that only runs Moonlight, full screen, for remote play.
{ modulesPath, pkgs, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ./disko.nix
  ];

  workstation.users.robin.admin = true;

  # Logs robin in on tty1 and runs Moonlight
  services.cage = {
    enable = true;
    user = "robin";
    program = "${pkgs.moonlight-qt}/bin/moonlight";
    extraArguments = [ "-s" ]; # Ctrl+Alt+F2 reaches a login prompt
  };
  hardware.graphics.enable = true;

  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    pulse.enable = true;
  };

  nixpkgs.hostPlatform = "x86_64-linux";
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };

  services.qemuGuest.enable = true;
  services.spice-vdagentd.enable = true;

  system.stateVersion = "26.11";
}
