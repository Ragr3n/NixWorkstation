# NixOS VM on the T480, running unstable with Hyprland.
{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ./disko.nix
  ];

  workstation = {
    users.robin = {
      admin = true;
      git = {
        name = "Ragr3n";
        email = "robin@ragren.com";
      };
    };

    hyprland.enable = true;
    vscode.enable = true;
    firefox.enable = true;
    theme.enable = true;
    ghostty.enable = true;
    starship.enable = true;

    git.enable = true;
    secrets.enable = true;
    commit-checks.enable = true;
  };

  nixpkgs.hostPlatform = "x86_64-linux";
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };

  services.qemuGuest.enable = true; # clean shutdown from the host
  services.spice-vdagentd.enable = true;

  # The release this host was installed with. Never change it.
  system.stateVersion = "27.05";
}
