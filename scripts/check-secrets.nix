# check-secrets.sh with its tools; the pre-commit hook and `nix flake check` use it.
{ writeShellApplication, git, gitleaks, jq }:

writeShellApplication {
  name = "check-secrets";
  runtimeInputs = [ git gitleaks jq ];
  text = builtins.readFile ./check-secrets.sh;
}
