# Proxmox VM for games: Steam in gamescope, streamed by Sunshine, on a passed-through NVIDIA GPU
{ modulesPath, pkgs, ... }:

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
      node = "proxmox-02";
      cores = 8;
      memory = 16384; # MiB
      diskSize = 256; # GiB, for games
      gpu = "nvidia"; # the resource mapping in Proxmox
      storage = "local-zfs";
      vlan = 201;
    };
    ssh.enable = true;
    tmux.enable = true;
    starship.enable = true;
    game-stream.enable = true;
    unfreePackages = [
      "nvidia-x11"
      # CUDA, for Sunshine's NVENC build
      "cuda_cudart" "cuda_nvcc" "libnvvm" "cccl" "cuda_crt"
    ];
  };

  # Static address on its one network card, whatever its name; no automatic DHCP profile beside it
  networking.networkmanager = {
    settings.main.no-auto-default = "*";
    ensureProfiles.profiles.static = {
      connection = {
        id = "static";
        type = "ethernet";
      };
      ipv4 = {
        method = "manual";
        address1 = "10.0.201.55/24,10.0.201.1";
        dns = "10.0.201.1;";
      };
      ipv6.method = "auto";
    };
  };

  services.sunshine = {
    # With CUDA, for NVIDIA's encoder (NVENC); nixpkgs' build only has Vulkan's
    package = pkgs.sunshine.override { cudaSupport = true; };
    # Addresses its web UI accepts changes from
    settings.csrf_allowed_origins = "https://pve-nixos-05,https://10.0.201.55";
  };

  # 1080p on the monitor, which games then render at too
  programs.steam.gamescopeSession.args = [ "-W" "1920" "-H" "1080" ];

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
