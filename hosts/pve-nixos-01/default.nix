# Proxmox VM
{ modulesPath, ... }:

{
  imports = [
    (modulesPath + "/profiles/qemu-guest.nix")
    ./disko.nix
  ];

  workstation = {
    users.robin = {
      admin = true;
      sshKeys = [ "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGGkAZg03spPiqxNGcsWlg/Q/Vc2TUHacRKLzIQnrCig robin@T480-nixos-01" ];
    };
    proxmox-guest.enable = true;
    ssh.enable = true;
    tmux.enable = true;
    starship.enable = true;
    secrets.enable = true;
  };

  virtualisation.proxmox = {
    node = "pve";
    cores = 2;
    memory = 4096; # MiB
  };

  security.sudo.wheelNeedsPassword = false;
  nix.settings.trusted-users = [ "@wheel" ];

  nixpkgs.hostPlatform = "x86_64-linux";
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };

  system.stateVersion = "26.11";
}
