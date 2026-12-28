# System side of VS Code: allows its unfree packages and turns on home.nix for
# every user.
{ config, lib, ... }:

{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    vscode.enable = lib.mkEnableOption "VS Code";
  };

  config = lib.mkIf config.workstation.vscode.enable {
    workstation.unfreePackages = [
      "vscode"
      "vscode-extension-anthropic-claude-code"
      "vscode-extension-ms-vscode-remote-remote-ssh"
    ];

    home-manager.sharedModules = [ { workstation.vscode.enable = lib.mkDefault true; } ];
  };
}
