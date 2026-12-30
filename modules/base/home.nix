# Home Manager settings for every user.
{ lib, osConfig, ... }:

{
  programs.bash = {
    enable = true;
    # n-secrets <Tab>: the repo's hosts, people and sync
    initExtra = ''
      _n_secrets() {
        local hosts
        hosts=$(ls ${lib.escapeShellArg "${osConfig.workstation.repoPath}/hosts"} 2>/dev/null)
        [ "$COMP_CWORD" -eq 1 ] && mapfile -t COMPREPLY < <(compgen -W "$hosts people sync" -- "''${COMP_WORDS[1]}")
      }
      complete -F _n_secrets n-secrets
    '';
  };

  # Zsh-style Tab: cycle through matches, list them at once, ignore case
  programs.readline = {
    enable = true;
    bindings = {
      "\\t" = "menu-complete";
      "\\e[Z" = "menu-complete-backward"; # Shift+Tab
    };
    variables = {
      show-all-if-ambiguous = true;
      menu-complete-display-prefix = true; # complete the common part first
      completion-ignore-case = true;
      completion-map-case = true; # - and _ match each other
      colored-stats = true;
      colored-completion-prefix = true;
      mark-symlinked-directories = true;
    };
  };
}
