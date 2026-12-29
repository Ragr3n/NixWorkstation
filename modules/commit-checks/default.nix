# Pre-commit hook that refuses secrets in the clear (scripts/check-secrets.sh).
# `git commit --no-verify` skips it.
{ config, lib, pkgs, ... }:

let
  inherit (config.workstation) repoOwner repoPath;
  hooks = pkgs.linkFarm "workstation-git-hooks" {
    pre-commit = lib.getExe (pkgs.callPackage ../../scripts/check-secrets.nix { });
  };
in
{
  options.workstation.commit-checks.enable =
    lib.mkEnableOption "a pre-commit check for secrets in the clear in this repo";

  config = lib.mkIf config.workstation.commit-checks.enable {
    home-manager.users.${repoOwner} = { lib, ... }: {
      home.activation.gitHooks = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [ -e ${lib.escapeShellArg repoPath}/.git ]; then
          run ${lib.getExe pkgs.git} -C ${lib.escapeShellArg repoPath} \
            config core.hooksPath ${hooks}
        fi
      '';
    };
  };
}
