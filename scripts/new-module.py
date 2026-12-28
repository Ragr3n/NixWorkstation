"""Make a new module: modules/<name>/default.nix with its enable option, and
with --home-manager also modules/<name>/home.nix, which default.nix loads for
every user and turns on. modules/default.nix imports every folder, so nothing
else needs editing. Run it from anywhere in the repo:

    nix run .#new-module -- zellij --home-manager --host T480-nixos-01

It writes the files, adds them to git (Nix ignores files git doesn't know),
optionally enables the module on hosts, and evaluates every host to check.
"""

import argparse
import re
import subprocess
import sys
from pathlib import Path

NIXOS_ONLY = """\
# @DESC@.
{ config, lib, pkgs, ... }:

{
  options.workstation = {
    @NAME@.enable = lib.mkEnableOption "@DESC@";
  };

  config = lib.mkIf config.workstation.@NAME@.enable {
    # environment.systemPackages = [ pkgs.@NAME@ ];
  };
}
"""

NIXOS_WITH_HM = """\
# System side of @DESC@: turns on home.nix for every user.
{ config, lib, ... }:

{
  # The Home Manager side, loaded for every user. It does nothing until it is
  # turned on, below.
  imports = [ { home-manager.sharedModules = [ ./home.nix ]; } ];

  options.workstation = {
    @NAME@.enable = lib.mkEnableOption "@DESC@";
  };

  config = lib.mkIf config.workstation.@NAME@.enable {
    # A user can opt out: home-manager.users.<name>.workstation.@NAME@.enable = false.
    home-manager.sharedModules = [ { workstation.@NAME@.enable = lib.mkDefault true; } ];
  };
}
"""

HOME_MANAGER = """\
# @DESC@ for the user. Turned on by default.nix.
{ config, lib, pkgs, ... }:

{
  options.workstation = {
    @NAME@.enable = lib.mkEnableOption "@DESC@";
  };

  config = lib.mkIf config.workstation.@NAME@.enable {
    # home.packages = [ pkgs.@NAME@ ];
  };
}
"""


def fail(message):
    sys.exit(f"new-module: {message}")


def fill(template, name, desc):
    return template.replace("@NAME@", name).replace("@DESC@", desc)


def repo_root():
    try:
        out = subprocess.run(["git", "rev-parse", "--show-toplevel"],
                             capture_output=True, text=True, check=True)
    except (OSError, subprocess.CalledProcessError):
        fail("run this inside the repo")
    root = Path(out.stdout.strip())
    if not (root / "flake.nix").is_file() or not (root / "modules/default.nix").is_file():
        fail(f"{root} doesn't look like this repo (no flake.nix or modules/default.nix)")
    return root


def enable_on_host(root, host, name):
    """Add `<name>.enable = true;` as the first line of the host's
    `workstation = {` block. Returns False if there's no such block."""
    path = root / "hosts" / host / "default.nix"
    lines = path.read_text().splitlines(keepends=True)
    for i, line in enumerate(lines):
        match = re.match(r"^(\s*)workstation = \{\s*$", line)
        if match:
            indent = match.group(1) + "  "
            lines.insert(i + 1, f"{indent}{name}.enable = true;\n")
            path.write_text("".join(lines))
            return True
    return False


def main():
    parser = argparse.ArgumentParser(
        description="Make a new module with its workstation.<name>.enable option.")
    parser.add_argument("name", help="module and option name, e.g. zellij or dev-tools")
    parser.add_argument("--home-manager", action="store_true",
                        help="also make a Home Manager module, for user programs and dotfiles")
    parser.add_argument("--description",
                        help='what it enables, for the option\'s docs (default: the name), e.g. "Zellij"')
    parser.add_argument("--host", action="append", default=[], metavar="HOST",
                        help="enable it on this host; repeat for more")
    parser.add_argument("--no-check", action="store_true",
                        help="skip evaluating the hosts afterwards")
    args = parser.parse_args()

    name = args.name
    if not re.fullmatch(r"[a-z][a-z0-9-]*", name):
        fail(f"'{name}': use lowercase letters, digits and dashes, starting with a letter")
    desc = args.description or name

    root = repo_root()
    hosts = sorted(p.name for p in (root / "hosts").iterdir() if p.is_dir())
    for host in args.host:
        if host not in hosts:
            fail(f"no host '{host}'; hosts are: {', '.join(hosts)}")

    folder = root / "modules" / name
    if folder.exists():
        fail(f"modules/{name} already exists")
    files = {folder / "default.nix": NIXOS_WITH_HM if args.home_manager else NIXOS_ONLY}
    if args.home_manager:
        files[folder / "home.nix"] = HOME_MANAGER

    folder.mkdir()

    for path, template in files.items():
        path.write_text(fill(template, name, desc))
        print(f"wrote {path.relative_to(root)}")
    subprocess.run(["git", "-C", str(root), "add", "--"] + [str(p) for p in files], check=True)
    print("added them to git")

    for host in args.host:
        if enable_on_host(root, host, name):
            print(f"enabled it in hosts/{host}/default.nix")
        else:
            print(f"hosts/{host}/default.nix has no `workstation = {{` block: "
                  f"add `workstation.{name}.enable = true;` yourself")

    if args.no_check:
        return
    print("checking every host evaluates...")
    failed = False
    for host in hosts:
        # The whole system, so a mistake in the module shows up, not just the option.
        result = subprocess.run(
            ["nix", "eval", "--raw", f"{root}#nixosConfigurations.{host}.config", "--apply",
             f"c: builtins.seq c.system.build.toplevel.drvPath (if c.workstation.{name}.enable then \"enabled\" else \"off\")"],
            capture_output=True, text=True)
        if result.returncode == 0:
            print(f"  {host}: ok, {result.stdout.strip()}")
        else:
            failed = True
            print(f"  {host}: failed\n{result.stderr.strip()}")
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
