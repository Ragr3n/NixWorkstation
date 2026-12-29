# Nix conventions

- A module is a folder: `modules/<name>/default.nix` for its option and system settings, and `home.nix` for its Home Manager side, which `default.nix` loads with `imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];`. Make one with `nix run .#new-module`
- Group module options in one block: `options.workstation = { foo = lib.mkOption { ... }; bar.enable = lib.mkEnableOption "..."; };`, not repeated dotted lines
- Never hardcode a username in shared modules or scripts. Users are `workstation.users`, set in each host's `default.nix`. Turn on a module's user side for everyone with `home-manager.sharedModules` and `lib.mkDefault`, and derive paths from `workstation.repoOwner`, `workstation.repoPath` and, in Home Manager, `workstation.dotfiles` and `config.lib.workstation.repoFile ./file` (the checkout for the repo owner, the Nix store for others)
- Don't set options to their default value or to a value another module already sets; check with `nix eval` first. Stricter-than-default settings are fine, with a comment saying what they change
- Keep everything host-specific in `hosts/<name>/`; `flake.nix` names no host and builds one per folder. Only what must be known before evaluation (the channel) goes in `host.nix`
- Nix only sees files git knows about: `git add` new files before evaluating, or use a `path:` flake reference (e.g. `nix eval path:.#...`)
