# Edits a host's secrets, keeping the keys in step first:
#   nix run .#secrets             this host's secrets/<host>.json
#   nix run .#secrets -- <host>   another host's
#   nix run .#secrets -- people   secrets/people.json, for the people only
#   nix run .#secrets -- sync     only the keys, e.g. after adding or removing one
# Then rebuild that host; every string in the file appears in /run/secrets.
#
# secrets/people.json is encrypted only for the people's keys, never a host's,
# so no machine decrypts it at boot. It holds what tools run from this repo
# need, such as the Proxmox clusters' API tokens (nix run .#nixmoxer).
#
# Keeping the keys in step means: save this host's public key, which the
# rebuild publishes as /var/lib/sops-nix/key.pub, to hosts/<host>/age.pub;
# write .sops.yaml, so each host's file is encrypted for that host's key and
# every person's (secrets/keys/<user>.pub); and re-encrypt the existing files
# for them. Only post-quantum age keys (age1pq1…) are accepted. .sops.yaml is
# JSON, which sops reads as YAML. See modules/nixos/secrets.nix.

root=$(git rev-parse --show-toplevel 2>/dev/null) || { echo "secrets: run this inside the repo" >&2; exit 1; }
cd "$root"
this=$(uname -n)

fail() { echo "secrets: $*" >&2; exit 1; }

key() {
  local value
  value=$(tr -d '[:space:]' < "$1")
  [[ $value == age1pq1* ]] || fail "$1 isn't a post-quantum age key (age1pq1…); make keys with age-keygen 1.4 or later"
  printf '%s' "$value"
}

target=${1:-$this}
[ -d hosts/people ] && fail "a host can't be called 'people': secrets/people.json is the people's own file"
if [ "$target" != sync ] && [ "$target" != people ] && [ ! -d "hosts/$target" ]; then
  fail "no host '$target' in hosts/"
fi

# This host's public key, if its rebuild has made one.
published=/var/lib/sops-nix/key.pub
if [ -d "hosts/$this" ] && [ -s "$published" ]; then
  pub=$(key "$published")
  saved=""
  [ -e "hosts/$this/age.pub" ] && saved=$(tr -d '[:space:]' < "hosts/$this/age.pub")
  if [ "$saved" != "$pub" ]; then
    printf '%s\n' "$pub" > "hosts/$this/age.pub"
    echo "saved this host's key to hosts/$this/age.pub"
  fi
fi

people=()
for f in secrets/keys/*.pub; do
  [ -e "$f" ] && people+=("$(key "$f")")
done
[ ${#people[@]} -gt 0 ] || fail "no keys in secrets/keys/; add yours with
  mkdir -p ~/.config/sops/age && age-keygen -o ~/.config/sops/age/keys.txt
  age-keygen -y ~/.config/sops/age/keys.txt > secrets/keys/\$USER.pub"

rules=()
for f in hosts/*/age.pub; do
  [ -s "$f" ] || continue
  host=$(basename "$(dirname "$f")")
  rules+=("$(jq -cn --arg re "^secrets/${host}\\.json\$" --arg host "$(key "$f")" \
    '{ path_regex: $re, key_groups: [ { age: ([ $host ] + $ARGS.positional) } ] }' --args "${people[@]}")")
done
# The people's own file: their keys only.
rules+=("$(jq -cn '{ path_regex: "^secrets/people\\.json$", key_groups: [ { age: $ARGS.positional } ] }' \
  --args "${people[@]}")")

jq -n '{ creation_rules: ($ARGS.positional | map(fromjson)) }' --args "${rules[@]}" > .sops.yaml.tmp
if cmp -s .sops.yaml.tmp .sops.yaml; then
  rm .sops.yaml.tmp
else
  mv .sops.yaml.tmp .sops.yaml
  echo "wrote .sops.yaml for ${#rules[@]} file rule(s) and ${#people[@]} person(s)"
fi

for f in secrets/*.json; do
  [ -e "$f" ] || continue
  sops updatekeys --yes "$f"
done

# Nix only sees files git knows about.
git add .sops.yaml secrets/keys/*.pub
for f in hosts/*/age.pub secrets/*.json; do
  [ -s "$f" ] && git add "$f"
done

[ "$target" = sync ] && exit 0

file=secrets/$target.json
[ "$target" = people ] || [ -s "hosts/$target/age.pub" ] || fail "no key for $target yet; turn on workstation.secrets for it, rebuild it, then run this there or copy its /var/lib/sops-nix/key.pub to hosts/$target/age.pub"
# 200: closed without changes.
sops edit "$file" || [ $? -eq 200 ]
[ -e "$file" ] && git add "$file"
if [ "$target" = people ]; then
  echo "saved; no host decrypts it. nix run .#nixmoxer reads its \"proxmox\" section"
elif [ "$target" = "$this" ]; then
  echo "rebuild to apply (n-rebuild); each string appears in /run/secrets/<name>"
else
  echo "rebuild $target to apply; each string appears in /run/secrets/<name> there"
fi
