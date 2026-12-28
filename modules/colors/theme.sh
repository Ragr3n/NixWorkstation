# Applies a colour theme to every app that has a template:
#   theme                 list the themes, marking the current one
#   theme <name>          apply a theme, and reload the apps that can
#   theme reload          apply the current theme again, e.g. after editing a
#                         template or theme
#   theme --activate      apply the current theme without reloading (rebuilds)
#
# A theme is modules/colors/themes/<name>.json: a wallpaper file name and its
# colours. A module adds a template with workstation.colors.templates; see
# modules/colors/home.nix for the template syntax. $manifest, set above by
# Nix, lists the themes folder, the wallpapers folder and every template.

# The temporary folder apply() fills templates into; removed on exit.
dir=""
trap '[ -z "$dir" ] || rm -rf "$dir"' EXIT

state=${XDG_STATE_HOME:-$HOME/.local/state}/workstation/theme
themes=$(jq -r .themes "$manifest")
wallpapers=$(jq -r .wallpapers "$manifest")
default=$(jq -r .default "$manifest")

usage() {
  cat <<'EOF'
theme                 list the themes, marking the current one
theme <name>          apply a theme, and reload the apps that can
theme reload          apply the current theme again, e.g. after editing a template
EOF
}

fail() { echo "theme: $*" >&2; exit 1; }
warn() { echo "theme: $*" >&2; }
names() { find "$themes" -maxdepth 1 -name '*.json' -printf '%f\n' | sed 's/\.json$//' | sort; }

current() {
  local name=""
  [ -s "$state" ] && name=$(<"$state")
  if [ -n "$name" ] && [ ! -e "$themes/$name.json" ]; then
    warn "the saved theme '$name' no longer exists; using '$default'"
    name=""
  fi
  echo "${name:-$default}"
}

# Fills in a template ($1) with a theme ($2) and a wallpaper path ($3, or empty
# for none). Lines containing {{wallpaper}} are left out without one.
# shellcheck disable=SC2016 # jq, not shell, expands these $names
render='
  ($theme[0]) as $t
  | ($t.colors + ($t.base16 // {}) + ($t.variants // {})) as $all
  | ($t.colors | to_entries | sort_by(.key)) as $loop
  | def strip: ltrimstr("#");
    def tag($name): "\\{\\{\\s*" + $name + "\\s*\\}\\}";
    $template | split("\n")
  | map(
      if test(tag("wallpaper")) and $wallpaper == "" then empty
      elif test(tag("name")) then
        . as $line | $loop[]
        | . as $e | $line
        | gsub(tag("name"); $e.key)
        | gsub(tag("value\\.stripped"); $e.value | strip)
        | gsub(tag("value"); $e.value)
      else . end)
  | map(
      gsub(tag("wallpaper"); $wallpaper)
      | gsub("\\{\\{\\s*(?<n>[a-z0-9_]+)(?<s>\\.stripped)?\\s*\\}\\}";
          if $all[.n] == null then error("no colour named \(.n) in this theme")
          elif .s then $all[.n] | strip
          else $all[.n] end))
  | join("\n")
  | if test("\\{\\{") then error("a {{...}} placeholder this syntax doesn\u0027t know is left") else . end
'

apply() {
  local name=$1 file="$themes/$1.json" wallpaper="" count i
  [ -e "$file" ] || fail "no theme '$name'; themes are: $(names | tr '\n' ' ')"
  # shellcheck disable=SC2016 # a jq regex, not a shell variable
  jq -e '(.colors | type == "object" and length > 0)
    and ([(.colors, .base16 // {}, .variants // {})[]] | all(type == "string" and test("^#[0-9a-f]{6}$")))' \
    "$file" >/dev/null || fail "$file: colours must be lowercase #rrggbb, under \"colors\", \"base16\" and \"variants\""

  local image
  image=$(jq -r '.wallpaper // ""' "$file")
  if [ -n "$image" ]; then
    if [ -f "$wallpapers/$image" ]; then
      wallpaper="$wallpapers/$image"
    else
      warn "wallpaper $wallpapers/$image is missing; '$name' is applied without it"
    fi
  fi

  # Everything is filled in before anything is written, so a mistake in one
  # template leaves every file as it was.
  dir=$(mktemp -d)
  count=$(jq '.templates | length' "$manifest")
  for ((i = 0; i < count; i++)); do
    local template
    template=$(jq -r ".templates[$i].template" "$manifest")
    jq -n -j -r --rawfile template "$template" --slurpfile theme "$file" \
      --arg wallpaper "$wallpaper" "$render" >"$dir/$i" 2>"$dir/error" ||
      fail "$template: $(sed 's/^jq: error[^:]*: //' "$dir/error")"
  done

  for ((i = 0; i < count; i++)); do
    local target
    target=$(jq -r ".templates[$i].target" "$manifest")
    mkdir -p "$(dirname "$target")"
    cp "$dir/$i" "$target.new"
    mv -f "$target.new" "$target"
  done

  mkdir -p "$(dirname "$state")"
  echo "$name" >"$state"
}

reload() {
  local name reload
  while IFS=$'\t' read -r name reload; do
    bash -c "$reload" || warn "reloading $name failed"
  done < <(jq -r '.templates[] | select(.reload != null) | [.name, .reload] | @tsv' "$manifest")
}

case "${1:-}" in
  "")
    now=$(current)
    names | while read -r name; do
      if [ "$name" = "$now" ]; then echo "* $name"; else echo "  $name"; fi
    done
    ;;
  --activate) apply "$(current)" ;;
  reload) apply "$(current)" && reload && echo "theme: applied $(current)" ;;
  -h | --help) usage ;;
  -*) fail "unknown option $1; see theme --help" ;;
  *) apply "$1" && reload && echo "theme: applied $1" ;;
esac
