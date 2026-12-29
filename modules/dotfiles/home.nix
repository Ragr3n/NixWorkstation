# Where this user's dotfiles are, as workstation.dotfiles, which the other
# modules link and write colours into. For the repo owner
# (workstation.repoOwner) it's the checkout's dotfiles/, so edits apply without
# a rebuild. Other users can't read the owner's home, so they get a copy in
# their own, refreshed from this repo by each rebuild. Both have the same layout,
# so the colour theme writes its files into either the same way.
#
# config.lib.workstation.repoFile follows the same rule for any file in this
# repo: the checkout's copy for the owner, the Nix store's for everyone else.
{ config, lib, osConfig, pkgs, inputs, ... }:

let
  cfg = config.workstation;
  owner = config.home.username == osConfig.workstation.repoOwner;
  copy = "${config.xdg.dataHome}/workstation/dotfiles";

  # Each user's own, left out of the copy and kept when it's refreshed: the
  # files the colour theme writes into dotfiles/, and the wallpapers, copied in
  # by hand. .gitignore lists the same files; modules/colors checks it does.
  local = [ "quickshell/wallpapers" ] ++ map (lib.removePrefix "${cfg.dotfiles}/")
    (lib.filter (lib.hasPrefix "${cfg.dotfiles}/")
      (map (t: t.target) (lib.attrValues cfg.colors.templates)));

  source = lib.fileset.toSource {
    root = ../../dotfiles;
    fileset = lib.fileset.difference ../../dotfiles (lib.fileset.unions
      (map (path: lib.fileset.maybeMissing (../../dotfiles + "/${path}")) local));
  };
in
{
  options.workstation.dotfiles = lib.mkOption {
    type = lib.types.str;
    readOnly = true;
    default = if owner then "${osConfig.workstation.repoPath}/dotfiles" else copy;
    defaultText = "<repoPath>/dotfiles for the repo owner, ~/.local/share/workstation/dotfiles for others";
    description = "Where this user's dotfiles are.";
  };

  config = lib.mkMerge [
    {
      lib.workstation.repoFile = path:
        if owner
        then osConfig.workstation.repoPath + lib.removePrefix "${inputs.self}" (toString path)
        else "${path}";
    }

    # Only for users with something that reads them.
    (lib.mkIf (!owner && (cfg.colors.enable || cfg.hyprland.enable || cfg.firefox.enable)) {
      # Before the colour theme, which writes its files into the copy. Writable,
      # so it can; --delete drops what the repo no longer has.
      home.activation.dotfiles = lib.hm.dag.entryBetween [ "colors" ] [ "writeBoundary" ] ''
        run mkdir -p ${lib.escapeShellArg copy}
        run ${lib.getExe pkgs.rsync} -rlt --chmod=u+w --delete \
          ${lib.concatMapStringsSep " " (path: "--exclude=${lib.escapeShellArg "/${path}"}") local} \
          ${source}/ ${lib.escapeShellArg copy}/
      '';
    })
  ];
}
