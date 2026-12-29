# VS Code with Nix and Python support, coloured by `theme` through the "Matugen" extension.
{ config, lib, osConfig, pkgs, ... }:

let
  # Writes its theme into its own folder, so it's copied out of the Nix store.
  matugenTheme = pkgs.vscode-utils.extensionFromVscodeMarketplace {
    publisher = "haikalllp";
    name = "matugen-theme";
    version = "1.0.2";
    sha256 = "sha256-fy3+e8MT5hh619pNyBPdMIZGnBpl70TOtO0YSnnay/Y=";
  };
  theme = osConfig.workstation.theme;
  themeDir = "${config.home.homeDirectory}/.vscode/extensions/haikalllp.matugen-theme-${matugenTheme.version}";
in
{
  options.workstation = {
    vscode.enable = lib.mkEnableOption "VS Code";
  };

  config = lib.mkIf config.workstation.vscode.enable {
    home.packages = [ pkgs.nil pkgs.nixfmt ]; # Nix language server and formatter

    programs.vscode = {
      enable = true;
      # VS Code can't pick a keyring on Hyprland. A flag, as VS Code writes argv.json.
      package = pkgs.vscode.override {
        commandLineArgs = "--password-store=gnome-libsecret";
      };
      profiles.default = {
        extensions = with pkgs.vscode-extensions; [
          jnoortheen.nix-ide
          anthropic.claude-code
          ms-python.python
          ms-python.debugpy
          charliermarsh.ruff
          bierner.markdown-mermaid
          ms-vscode-remote.remote-ssh
        ];
        userSettings = {
          "nix.enableLanguageServer" = true;
          "nix.serverPath" = "nil";
          "nix.serverSettings".nil.formatting.command = [ "nixfmt" ];
          "workbench.colorTheme" = "Matugen";
        } // lib.optionalAttrs (theme.enable && theme.fonts.monospace != null) {
          "editor.fontFamily" = theme.fonts.monospace.name;
          "terminal.integrated.fontFamily" = theme.fonts.monospace.name;
        };
      };
    };

    # The path the extension reads
    workstation.colors.templates.vscode = {
      template = ./colors;
      target = "${config.xdg.cacheHome}/matugen/vscode-colors";
    };

    # Copied once per version
    home.activation.vscodeMatugenTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -d ${lib.escapeShellArg themeDir} ]; then
        run mkdir -p ${lib.escapeShellArg themeDir}
        run cp -rT ${matugenTheme}/share/vscode/extensions/haikalllp.matugen-theme ${lib.escapeShellArg themeDir}
        run chmod -R u+w ${lib.escapeShellArg themeDir}
      fi
    '';
  };
}
