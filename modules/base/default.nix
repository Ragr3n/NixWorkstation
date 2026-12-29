# What every host needs: users, locale, network, Nix.
{ config, inputs, lib, pkgs, ... }:

let
  cfg = config.workstation;
  names = builtins.attrNames cfg.users;
in
{
  # The Home Manager side, for every user: bash.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    # Other modules add per-user settings here too, such as modules/git.
    users = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options = {
          admin = lib.mkEnableOption "sudo, and other groups that control the machine";
        };
      });
      example = lib.literalExpression "{ alice.admin = true; bob = { }; }";
      description = ''
        Login accounts, by name. Each gets Home Manager, with the user side of
        every module the host enables. Every host sets them in
        hosts/<name>/default.nix.
      '';
    };

    repoOwner = lib.mkOption {
      type = lib.types.enum names;
      default =
        if builtins.length names == 1 then builtins.head names
        else throw "workstation.repoOwner: with more than one user, set which one has the repo";
      defaultText = "the only user";
      description = ''
        The user whose home holds the repo (repoPath). Their dotfiles link into it,
        so edits apply without a rebuild; other users get a copy, refreshed by
        each rebuild (modules/dotfiles/home.nix).
      '';
    };

    repoPath = lib.mkOption {
      type = lib.types.str;
      default = "${config.users.users.${cfg.repoOwner}.home}/Code/NixWorkstation2";
      defaultText = "<home of workstation.repoOwner>/Code/NixWorkstation2";
      description = ''
        Where this repo is checked out on the machine. install.sh copies it here,
        and Home Manager links the repo owner's dotfiles/ from here.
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

    # install.sh sets the passwords; change them later with `passwd`. Admins get
    # sudo and the networkmanager group.
    users.users = lib.mkMerge [
      (lib.mapAttrs (_: user: {
        isNormalUser = true;
        extraGroups = lib.optionals user.admin [ "wheel" "networkmanager" ];
      }) cfg.users)
      { root.hashedPassword = "!"; } # no root login, use sudo
    ];
    security.sudo.execWheelOnly = true;

    # Connect to Wi-Fi with `nmtui`. The firewall is on by default with no open
    # ports, and SSH stays off unless a host enables it.
    networking.networkmanager.enable = true;

    hardware.enableRedistributableFirmware = true;

    # n-<app> for each of the flake's apps (n-secrets, n-new-module...): runs
    # `nix run .#<app>` in this repo's checkout, from any folder, so it always
    # runs the scripts as they are in the checkout.
    environment.systemPackages = [ pkgs.git ] ++ map (app:
      pkgs.writeShellScriptBin "n-${app}" ''
        cd ${lib.escapeShellArg cfg.repoPath} 2>/dev/null ||
          { echo "n-${app}: no checkout of the repo at ${cfg.repoPath}" >&2; exit 1; }
        exec nix run --option warn-dirty false .#${app} -- "$@"
      '') (lib.attrNames inputs.self.apps.x86_64-linux);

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

    home-manager.users = lib.genAttrs names (_: {
      home.stateVersion = config.system.stateVersion;
    });
  };
}
