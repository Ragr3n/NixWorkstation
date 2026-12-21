# Nix conventions

- Group module options in one block: `options.workstation = { foo = lib.mkOption { ... }; bar.enable = lib.mkEnableOption "..."; };`, not repeated dotted lines
- Never hardcode the username in shared modules or scripts. Use `workstation.user`, set in each host's `default.nix`, and derive paths from it
- Don't set options to their default value or to a value another module already sets; check with `nix eval` first. Stricter-than-default settings are fine, with a comment saying what they change
- Keep everything host-specific in `hosts/<name>/`; `flake.nix` names no host and builds one per folder. Only what must be known before evaluation (the channel) goes in `host.nix`
- Nix only sees files git knows about: `git add` new files before evaluating, or use a `path:` flake reference (e.g. `nix eval path:.#...`)
