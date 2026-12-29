# workstation.dotfiles: the checkout's dotfiles/ for the repo owner, so edits apply without a
# rebuild, and a copy refreshed on each rebuild for other users. repoFile does the same per file.
{ config, lib, osConfig, pkgs, inputs, ... }:

let
  cfg = config.workstation;
  owner = config.home.username == osConfig.workstation.repoOwner;
  copy = "${config.xdg.dataHome}/workstation/dotfiles";

  # Kept out of the copy: what `theme` writes, and the wallpapers. .gitignore lists the same.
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

    (lib.mkIf (!owner && (cfg.colors.enable || cfg.hyprland.enable || cfg.firefox.enable)) {
      # Before `theme`, which writes into the copy
      home.activation.dotfiles = lib.hm.dag.entryBetween [ "colors" ] [ "writeBoundary" ] ''
        run mkdir -p ${lib.escapeShellArg copy}
        run ${lib.getExe pkgs.rsync} -rlt --chmod=u+w --delete \
          ${lib.concatMapStringsSep " " (path: "--exclude=${lib.escapeShellArg "/${path}"}") local} \
          ${source}/ ${lib.escapeShellArg copy}/
      '';
    })
  ];
}
