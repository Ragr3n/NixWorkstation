# scripts/check-secrets.sh, with what it needs. Used as the repo's pre-commit
# hook (modules/nixos/commit-checks.nix) and by `nix flake check`.
{ writeShellApplication, git, gitleaks, jq }:

writeShellApplication {
  name = "check-secrets";
  runtimeInputs = [ git gitleaks jq ];
  text = builtins.readFile ./check-secrets.sh;
}
