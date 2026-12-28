# VS Code with Nix and Python support, in the colour theme (modules/colors)
# through the "Matugen" theme extension, which reads a file the theme writes.
{ config, lib, osConfig, pkgs, ... }:

let
  # Builds its "Matugen" theme from ~/.cache/matugen/vscode-colors and writes it
  # into its own folder, so it has to be copied out of the read-only Nix store.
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
      # VS Code doesn't recognise Hyprland as a desktop, so it can't pick a
      # keyring itself; this is GNOME Keyring (modules/hyprland).
      # A flag rather than argv.json, which VS Code needs to write itself.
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

    # The extension's "Matugen" theme reads this path.
    workstation.colors.templates.vscode = {
      template = ./colors;
      target = "${config.xdg.cacheHome}/matugen/vscode-colors";
    };

    # Copied once per version; the extension keeps its generated themes there.
    home.activation.vscodeMatugenTheme = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [ ! -d ${lib.escapeShellArg themeDir} ]; then
        run mkdir -p ${lib.escapeShellArg themeDir}
        run cp -rT ${matugenTheme}/share/vscode/extensions/haikalllp.matugen-theme ${lib.escapeShellArg themeDir}
        run chmod -R u+w ${lib.escapeShellArg themeDir}
      fi
    '';
  };
}
