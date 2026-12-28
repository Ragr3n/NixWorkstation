# Checks each commit to this repo for secrets, keys and other sensitive data
# in the clear, and refuses the commit if it finds any. Activation points the
# repo owner's checkout (workstation.repoPath) at a pre-commit hook that runs
# scripts/check-secrets.sh on the staged changes. `git commit --no-verify`
# skips it; `nix flake check` runs the same checks on the whole repo.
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
