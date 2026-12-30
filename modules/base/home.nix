# Home Manager settings for every user.
{ lib, osConfig, ... }:

{
  programs.bash = {
    enable = true;
    # n-secrets <Tab>: the repo's hosts, people and sync
    # n-bootstrap-vm <Tab>: the repo's hosts and this machine's libvirt VMs
    initExtra = ''
      _n_secrets() {
        local hosts
        hosts=$(ls ${lib.escapeShellArg "${osConfig.workstation.repoPath}/hosts"} 2>/dev/null)
        [ "$COMP_CWORD" -eq 1 ] && mapfile -t COMPREPLY < <(compgen -W "$hosts people sync" -- "''${COMP_WORDS[1]}")
      }
      complete -F _n_secrets n-secrets

      _n_bootstrap_vm() {
        local repo=${lib.escapeShellArg osConfig.workstation.repoPath} cur=''${COMP_WORDS[COMP_CWORD]} names
        case ''${COMP_WORDS[COMP_CWORD-1]} in --cluster | --node) return ;; esac
        if [[ $cur == -* ]]; then
          mapfile -t COMPREPLY < <(compgen -W "--cluster --node" -- "$cur")
          return
        fi
        names="$(ls "$repo/hosts" 2>/dev/null) $(cd "$repo" 2>/dev/null &&
          nix --option warn-dirty false eval --raw ".#nixosConfigurations.$(uname -n).config.workstation.virtualisation.vms" \
            --apply 'vms: toString (builtins.attrNames vms)' 2>/dev/null)"
        mapfile -t COMPREPLY < <(compgen -W "$names" -- "$cur" | sort -u)
      }
      complete -F _n_bootstrap_vm n-bootstrap-vm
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
