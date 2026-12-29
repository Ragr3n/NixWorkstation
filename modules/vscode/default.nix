{ config, lib, ... }:

{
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
