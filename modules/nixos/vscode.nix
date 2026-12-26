# System side of VS Code: allows its unfree packages and enables
# modules/home-manager/vscode.nix for every user.
{ config, lib, ... }:

{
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
