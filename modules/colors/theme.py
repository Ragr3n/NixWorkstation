"""Applies a colour theme to every app that has a template:

    theme                 list the themes, marking the current one
    theme <name>          apply a theme, and reload the apps that can
    theme reload          apply the current theme again, e.g. after editing a
                          template or theme
    theme --activate      apply the current theme without reloading (rebuilds)
    theme import <scheme> [<name>]
                          turn a base16 scheme (YAML or JSON) into a theme

A theme is modules/colors/themes/<name>.json: a wallpaper file name and its
colours. A module adds a template with workstation.colors.templates; see
modules/colors/home.nix for the template syntax. MANIFEST, filled in by Nix,
lists the themes folder, the wallpapers folder and every template.
"""

import colorsys
import json
import os
import re
import subprocess
import sys
from pathlib import Path

import yaml

MANIFEST = "@manifest@"

USAGE = """\
theme                 list the themes, marking the current one
theme <name>          apply a theme, and reload the apps that can
theme reload          apply the current theme again, e.g. after editing a template
theme import <scheme> [<name>]
                      turn a base16 scheme (YAML or JSON) into a theme; the name
                      defaults to the scheme's own"""

COLOUR = re.compile(r"^#[0-9a-f]{6}$")

manifest = json.loads(Path(MANIFEST).read_text())
themes = Path(manifest["themes"])
wallpapers = Path(manifest["wallpapers"])
default = manifest["default"]
state = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "workstation/theme"


class Failure(Exception):
    """A mistake in a template or scheme, reported as "theme: <file>: <why>"."""


def fail(message):
    print(f"theme: {message}", file=sys.stderr)
    sys.exit(1)


def warn(message):
    print(f"theme: {message}", file=sys.stderr)


def names():
    return sorted(path.stem for path in themes.glob("*.json"))


def current():
    """The theme `theme <name>` last applied, else the host's default."""
    name = state.read_text().strip() if state.is_file() else ""
    if name and not (themes / f"{name}.json").exists():
        warn(f"the saved theme '{name}' no longer exists; using '{default}'")
        name = ""
    return name or default


# Templates ----------------------------------------------------------------

def tag(name):
    return re.compile(r"\{\{\s*" + name + r"\s*\}\}")


WALLPAPER = tag("wallpaper")
NAME, VALUE, VALUE_STRIPPED = tag("name"), tag("value"), tag(r"value\.stripped")
ANY = re.compile(r"\{\{\s*(?P<name>[a-z0-9_]+)(?P<stripped>\.stripped)?\s*\}\}")


def render(template, theme, wallpaper):
    """Fills in a template with a theme's colours and a wallpaper path (or ""
    for none). Lines containing {{wallpaper}} are left out without one; a line
    containing {{name}} is repeated for each of "colors", alphabetically."""
    colours = theme["colors"] | (theme.get("base16") or {}) | (theme.get("variants") or {})
    loop = sorted(theme["colors"].items())

    def colour(match):
        name = match["name"]
        if name not in colours:
            raise Failure(f"no colour named {name} in this theme")
        return colours[name].removeprefix("#") if match["stripped"] else colours[name]

    lines = []
    for line in template.split("\n"):
        if WALLPAPER.search(line) and not wallpaper:
            continue
        if NAME.search(line):
            for name, value in loop:
                looped = NAME.sub(lambda _: name, line)
                looped = VALUE_STRIPPED.sub(lambda _: value.removeprefix("#"), looped)
                lines.append(VALUE.sub(lambda _: value, looped))
        else:
            lines.append(line)
    lines = [ANY.sub(colour, WALLPAPER.sub(lambda _: wallpaper, line)) for line in lines]

    text = "\n".join(lines)
    if "{{" in text:
        raise Failure("a {{...}} placeholder this syntax doesn't know is left")
    return text


def load_theme(name):
    file = themes / f"{name}.json"
    if not file.exists():
        fail(f"no theme '{name}'; themes are: {' '.join(names())}")
    problem = f"{file}: colours must be lowercase #rrggbb, under \"colors\", \"base16\" and \"variants\""
    try:
        theme = json.loads(file.read_text())
    except ValueError:
        fail(problem)
    if not isinstance(theme, dict):
        fail(problem)
    groups = [theme.get("colors"), theme.get("base16") or {}, theme.get("variants") or {}]
    if not groups[0] or not all(isinstance(g, dict) for g in groups):
        fail(problem)
    if not all(isinstance(c, str) and COLOUR.match(c) for g in groups for c in g.values()):
        fail(problem)
    return theme


def apply(name):
    theme = load_theme(name)

    wallpaper = ""
    if image := theme.get("wallpaper"):
        if (wallpapers / image).is_file():
            wallpaper = str(wallpapers / image)
        else:
            warn(f"wallpaper {wallpapers / image} is missing; '{name}' is applied without it")

    # Everything is filled in before anything is written, so a mistake in one
    # template leaves every file as it was.
    filled = []
    for t in manifest["templates"]:
        try:
            filled.append((Path(t["target"]), render(Path(t["template"]).read_text(), theme, wallpaper)))
        except (Failure, OSError) as e:
            fail(f"{t['template']}: {e}")

    for target, text in filled:
        target.parent.mkdir(parents=True, exist_ok=True)
        new = target.with_name(target.name + ".new")
        new.write_text(text)
        new.replace(target)

    state.parent.mkdir(parents=True, exist_ok=True)
    state.write_text(name + "\n")


def reload():
    """Runs each template's reload command, which makes its app reread it."""
    for t in manifest["templates"]:
        if t["reload"] is not None and subprocess.run(["bash", "-c", t["reload"]]).returncode != 0:
            warn(f"reloading {t['name']} failed")


# base16 -------------------------------------------------------------------

# base16 has 16 colours; the themes use Material's names for the roles they
# play. Each role takes the base16 colour muted-orange uses for it: base00-03
# are backgrounds from darkest to lightest, base04-07 outlines and text from
# faintest to brightest, then red, orange, yellow, green, cyan, blue, purple
# and brown. Green (base0b) and purple (base0e) are only used through base16.
MATERIAL = {
    "base00": ["background", "surface", "surface_dim", "surface_container_low", "inverse_on_surface",
               "on_primary", "on_primary_container", "on_primary_fixed",
               "on_secondary", "on_secondary_container", "on_secondary_fixed",
               "on_tertiary", "on_tertiary_container", "on_tertiary_fixed", "on_error"],
    "base01": ["surface_container_lowest", "surface_container",
               "on_primary_fixed_variant", "on_secondary_fixed_variant", "on_tertiary_fixed_variant"],
    "base02": ["surface_container_high", "surface_variant", "error_container"],
    "base03": ["surface_container_highest", "surface_bright", "outline_variant"],
    "base04": ["outline"],
    "base05": ["on_surface_variant"],
    "base07": ["on_surface", "on_background", "inverse_surface", "on_error_container"],
    "base08": ["error"],
    "base09": ["primary", "primary_fixed", "source_color", "surface_tint"],
    "base0a": ["tertiary", "tertiary_fixed"],
    "base0c": ["secondary", "secondary_fixed"],
    "base0d": ["secondary_container", "secondary_fixed_dim"],
    "base0f": ["primary_container", "primary_fixed_dim", "inverse_primary",
               "tertiary_container", "tertiary_fixed_dim"],
}
BLACK = ["scrim", "shadow"]


def hsl(colour):
    r, g, b = (int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5))
    h, lightness, s = colorsys.rgb_to_hls(r, g, b)
    return [h, s, lightness]


def rgb(h, s, lightness):
    # Rounded half up, as matugen does.
    return "#" + "".join(f"{int(c * 255 + 0.5):02x}" for c in colorsys.hls_to_rgb(h, lightness, s))


def clamp(x):
    return min(max(x, 0), 1)


def vivid(colour, saturate=0, lighten=0):
    """matugen's "auto_lightness: lighten" then "saturate: saturate, hsl",
    without rounding to hex in between, as matugen does."""
    h, s, lightness = hsl(colour)
    return rgb(h, clamp(s + saturate / 100), clamp(lightness + lighten / 100))


def from_base16(scheme):
    """Turns a base16 scheme, classic ({"scheme": …, "base00": "282828", …}) or
    tinted-theming ({"name": …, "palette": {"base00": "#282828", …}}), into a
    theme. Raises Failure for a missing or bad colour."""
    palette = scheme.get("palette") or scheme
    palette = {str(k).lower(): v for k, v in palette.items()} if isinstance(palette, dict) else {}

    base16 = {}
    for i in range(16):
        key = f"base0{i:x}"
        if not palette.get(key):
            raise Failure(f"the scheme has no {key}")
        value = str(palette[key]).removeprefix("#").lower()
        if not re.fullmatch(r"[0-9a-f]{6}", value):
            raise Failure(f"{key} isn't a colour: {value}")
        base16[key] = "#" + value

    colors = {name: base16[key] for key, roles in MATERIAL.items() for name in roles}
    colors |= {name: "#000000" for name in BLACK}
    c = dict(sorted(colors.items()))

    # Darker on a dark theme, lighter on a light one, as auto_lightness does.
    shade = -10 if hsl(base16["base00"])[2] < 0.5 else 10
    variants = {
        "on_surface_vivid": vivid(c["on_surface"], saturate=70),
        "secondary_vivid": vivid(c["secondary"], saturate=20),
        "tertiary_vivid": vivid(c["tertiary"], saturate=15),
        "secondary_container_vivid": vivid(c["secondary_container"], saturate=20),
        "surface_tint_vivid": vivid(c["surface_tint"], saturate=15),
        "secondary_vivid_dim": vivid(c["secondary"], saturate=20, lighten=shade),
        "tertiary_vivid_dim": vivid(c["tertiary"], saturate=15, lighten=shade),
        "primary_dim": vivid(c["primary"], lighten=shade),
        "tertiary_dim": vivid(c["tertiary"], lighten=shade),
        "primary_container_vivid": vivid(c["primary_container"], saturate=10),
    }
    return {"wallpaper": "", "colors": c, "base16": base16, "variants": variants}


def import_scheme(path, name):
    """Writes themes/<name>.json from a base16 scheme, named after the scheme
    unless a name is given. It has no wallpaper; add one by hand if you like."""
    source = Path(path)
    if not source.is_file():
        fail(f"no file {path}")
    try:
        # BaseLoader keeps every value a string: 282828 and 1e5000 stay colours.
        scheme = yaml.load(source.read_text(), Loader=yaml.BaseLoader)
    except (yaml.YAMLError, UnicodeDecodeError):
        fail(f"{path} isn't YAML or JSON")
    if not isinstance(scheme, dict):
        scheme = {}

    if not name:
        own = scheme.get("name") or scheme.get("scheme") or ""
        name = re.sub(r"[^a-z0-9]+", "-", str(own).lower()).strip("-")
        if not name:
            fail(f"{path} has no name; give one: theme import {path} <name>")
    if not re.fullmatch(r"[a-z0-9][a-z0-9-]*", name):
        fail(f"'{name}' can't be a theme name: use a-z, 0-9 and -")
    if name in ("reload", "import"):
        fail(f"'{name}' is a command, so it can't be a theme name")
    file = themes / f"{name}.json"
    if file.exists():
        fail(f"there is already a theme '{name}'; give another name: theme import {path} <name>")
    if not os.access(themes, os.W_OK):
        fail(f"can't write to {themes}: only the repo owner can add themes")

    try:
        theme = from_base16(scheme)
    except Failure as e:
        fail(f"{path}: {e}")
    new = file.with_name(file.name + ".new")
    new.write_text(json.dumps(theme, indent=2) + "\n")
    new.replace(file)
    print(f"theme: wrote {file}")
    print(f"theme: apply it with 'theme {name}', and git add it to keep it")


# Commands -----------------------------------------------------------------

def main(args):
    # Reload commands print too; keep their output in order with ours.
    sys.stdout.reconfigure(line_buffering=True)
    command = args[0] if args else ""
    if command == "":
        now = current()
        for name in names():
            print(f"* {name}" if name == now else f"  {name}")
    elif command == "--activate":
        apply(current())
    elif command == "reload":
        name = current()
        apply(name)
        reload()
        print(f"theme: applied {name}")
    elif command == "import":
        if not 2 <= len(args) <= 3:
            fail("usage: theme import <scheme> [<name>]")
        import_scheme(args[1], args[2] if len(args) == 3 else "")
    elif command in ("-h", "--help"):
        print(USAGE)
    elif command.startswith("-"):
        fail(f"unknown option {command}; see theme --help")
    else:
        apply(command)
        reload()
        print(f"theme: applied {command}")


if __name__ == "__main__":
    main(sys.argv[1:])
