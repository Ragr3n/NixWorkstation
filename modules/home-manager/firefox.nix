# Firefox with uBlock Origin and Bitwarden, and a profile whose chrome/ folder is
# dotfiles/firefox, so userChrome.css applies on the next Firefox start without
# a rebuild. Firefox installs the extensions from addons.mozilla.org on first
# start and keeps them up to date; enterprise policy stops them from being
# removed or disabled.
{ config, lib, osConfig, ... }:

let
  dir = "${osConfig.workstation.repoPath}/dotfiles/firefox";
  profile = "${config.programs.firefox.configPath}/default";

  # Installs an extension from addons.mozilla.org by its slug in the add-on's URL.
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
          # Hides the New Tab weather card: the first for the page's newer
          # ("Nova") design, the second for the older one.
          "browser.newtabpage.activity-stream.widgets.weather.enabled" = false;
          "browser.newtabpage.activity-stream.showWeather" = false;
          # No sponsored shortcuts on the New Tab page.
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

    # Git-ignored; userChrome.css imports it.
    workstation.matugen.templates.firefox = {
      input = "${osConfig.workstation.repoPath}/dotfiles/matugen/templates/firefox-colors.css";
      output = "${dir}/colors.css";
    };
  };
}
