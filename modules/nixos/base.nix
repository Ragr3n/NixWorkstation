# What every host needs: user, locale, network, Nix.
{ config, lib, pkgs, ... }:

let
  inherit (config.workstation) user;
in
{
  options.workstation = {
    user = lib.mkOption {
      type = lib.types.str;
      example = "alice";
      description = "Login name of the main user. Every host sets it in hosts/<name>/default.nix.";
    };

    repoPath = lib.mkOption {
      type = lib.types.str;
      default = "${config.users.users.${user}.home}/Code/NixWorkstation2";
      defaultText = "<home of workstation.user>/Code/NixWorkstation2";
      description = ''
        Where this repo is checked out on the machine. install.sh copies it here,
        and Home Manager links dotfiles/ from here.
      '';
    };

    unfreePackages = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "vscode" ];
      description = "Names of the only unfree packages allowed. Modules add to it.";
    };
  };

  config = {
    boot.loader.efi.canTouchEfiVariables = true;
    boot.tmp.cleanOnBoot = true;
    zramSwap.enable = true;

    time.timeZone = "Europe/Stockholm";
    i18n.extraLocaleSettings.LC_TIME = "sv_SE.UTF-8";
    console.keyMap = "sv-latin1";

    # install.sh sets the password; change it later with `passwd`.
    users.users.${user} = {
      isNormalUser = true;
      extraGroups = [ "wheel" "networkmanager" ];
    };
    users.users.root.hashedPassword = "!"; # no root login, use sudo
    security.sudo.execWheelOnly = true;

    # Connect to Wi-Fi with `nmtui`. The firewall is on by default with no open
    # ports, and SSH stays off unless a host enables it.
    networking.networkmanager.enable = true;

    hardware.enableRedistributableFirmware = true;

    environment.systemPackages = [ pkgs.git pkgs.vim ];

    # Apply this repo's config for this host; its name is the flake attribute.
    environment.shellAliases.n-rebuild = "sudo nixos-rebuild switch --flake "
      + lib.escapeShellArg "${config.workstation.repoPath}#${config.networking.hostName}";

    nixpkgs.config.allowUnfreePredicate = pkg:
      builtins.elem (lib.getName pkg) config.workstation.unfreePackages;
    programs.nix-ld.enable = true;
    nix.settings.experimental-features = [ "nix-command" "flakes" ];
    nix.gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 14d";
    };

    home-manager.users.${user}.home.stateVersion = config.system.stateVersion;
  };
}
