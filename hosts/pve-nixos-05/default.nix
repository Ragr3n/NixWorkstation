# Proxmox VM for games: Steam in gamescope, streamed by Sunshine, on a passed-through NVIDIA GPU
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
    proxmox-guest = {
      enable = true;
      diskSize = 256; # GiB, for games
      gpu = "nvidia"; # the resource mapping in Proxmox
    };
    ssh.enable = true;
    tmux.enable = true;
    starship.enable = true;
    game-stream.enable = true;
    unfreePackages = [ "nvidia-x11" ];
  };

  virtualisation.proxmox = {
    node = "pve";
    cores = 8;
    memory = 16384; # MiB
  };

  # RTX 20xx/GTX 16xx or newer: NVIDIA's open kernel modules
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.nvidia = {
    open = true;
    nvidiaSettings = false; # an X11 settings app, of no use in gamescope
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
