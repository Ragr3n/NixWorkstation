# Headless server, a VM on the Proxmox cluster. Made with n-nixmoxer, updated with n-deploy.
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

    # 32 GiB on local-lvm, on vmbr0. Only read when nixmoxer makes the VM.
    proxmox-guest.enable = true;

    ssh.enable = true;
    tmux.enable = true;
    starship.enable = true;
    secrets.enable = true;
  };

  virtualisation.proxmox = {
    node = "pve"; # or pick one: n-nixmoxer --node <node> pve-nixos-01
    cores = 2;
    memory = 4096; # MiB
  };

  # n-deploy switches it over SSH as robin, who has no password. Wheel can already become
  # root, so trusting it adds nothing.
  security.sudo.wheelNeedsPassword = false;
  nix.settings.trusted-users = [ "@wheel" ];

  nixpkgs.hostPlatform = "x86_64-linux";
  boot.loader.systemd-boot = {
    enable = true;
    configurationLimit = 10;
  };

  # The release this host was installed with. Never change it.
  system.stateVersion = "26.11";
}
