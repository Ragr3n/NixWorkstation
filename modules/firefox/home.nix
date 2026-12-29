# Firefox with uBlock Origin and Bitwarden, kept installed by policy, and chrome/ linked to
# dotfiles/firefox.
{ config, lib, ... }:

let
  dir = "${config.workstation.dotfiles}/firefox";
  profile = "${config.programs.firefox.configPath}/default";

  # By the slug in the add-on's URL
  extension = slug: {
    installation_mode = "force_installed";
    install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
  };
in
{
  options.workstation = {
    firefox.enable = lib.mkEnableOption "Firefox with uBlock Origin, Bitwarden and userChrome.css";
  };

  config = lib.mkIf config.workstation.firefox.enable {
    programs.firefox = {
      enable = true;
      profiles.default = { 
        settings = {
          "extensions.activeThemeID" = "default-theme@mozilla.org";
          "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
          "widget.gtk.libadwaita-colors.enabled" = false;
          # Hides the New Tab weather card (new and old design)
          "browser.newtabpage.activity-stream.widgets.weather.enabled" = false;
          "browser.newtabpage.activity-stream.showWeather" = false;
          "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
        };
      };
      policies = {
        ExtensionSettings = {
          "uBlock0@raymondhill.net" = extension "ublock-origin";
          "{446900e4-71c2-419f-a6a7-df9c091e268b}" = extension "bitwarden-password-manager";
        };
      };
    };

    home.file."${profile}/chrome".source = config.lib.file.mkOutOfStoreSymlink dir;

    # Written by `theme`; restart Firefox to see it
    workstation.colors.templates.firefox = {
      template = ./colors.css;
      target = "${dir}/colors.css";
    };
  };
}
