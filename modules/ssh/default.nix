# SSH logins with keys only, for the keys each user lists in the host:
#   workstation.users.alice.sshKeys = [ "ssh-ed25519 AAAA… alice@laptop" ];
{ config, lib, ... }:

{
  options.workstation = {
    ssh.enable = lib.mkEnableOption "logins over SSH, with keys only";

    users = lib.mkOption {
      type = lib.types.attrsOf (lib.types.submodule {
        options.sshKeys = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [ ];
          example = [ "ssh-ed25519 AAAAC3Nza… alice@laptop" ];
          description = "Public keys that can log in as this user over SSH.";
        };
      });
    };
  };

  config = lib.mkIf config.workstation.ssh.enable {
    services.openssh = {
      enable = true;
      settings = {
        # Stricter than the defaults
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
        PermitRootLogin = "no";
      };
    };

    users.users = lib.mapAttrs (_: user: {
      openssh.authorizedKeys.keys = user.sshKeys;
    }) config.workstation.users;
  };
}
