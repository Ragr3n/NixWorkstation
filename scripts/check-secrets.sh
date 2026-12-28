# Refuses secrets, keys and other sensitive data in the clear.
#
#   check-secrets          check what is staged (the pre-commit hook)
#   check-secrets <dir>    check every file under <dir> (nix flake check)
#
# Besides gitleaks' rules for tokens, passwords and private keys, it checks
# what gitleaks doesn't know about:
#   - age private keys, post-quantum ones included, in any file
#   - secrets/<host>.json and people.json: every value is sops-encrypted
#     (apart from keys with sops' unencrypted suffix), for post-quantum age
#     recipients only
#   - secrets/ holds only <host>.json, people.json and keys/<name>.pub
#   - hosts/<name>/age.pub and secrets/keys/<name>.pub hold one
#     post-quantum public key each

failed=0
fail() {
  echo "check-secrets: $1: $2" >&2
  failed=1
}

# Lists what is wrong with a sops file, one problem a line.
# shellcheck disable=SC2016 # jq, not shell, expands these $names
sops_problems='
  if type != "object" or (.sops | type) != "object" then
    "not encrypted with sops"
  else
    .sops.unencrypted_suffix as $suffix
    | (del(.sops) | paths(scalars) as $path
        | select(($suffix != null
            and ($path | any(type == "string" and endswith($suffix)))) | not)
        | select(getpath($path) | type == "string" and startswith("ENC[") | not)
        | "value in the clear: \($path | map(tostring) | join("/"))"),
      (if (.sops.age // []) == [] then "no age recipients" else empty end),
      ((.sops.age // [])[] | select(.recipient | startswith("age1pq1") | not)
        | "recipient is not post-quantum: \(.recipient[0:20])..."),
      (("pgp", "kms", "gcp_kms", "azure_kv", "hc_vault") as $kind
        | select((.sops[$kind] // []) != [])
        | "\($kind) keys: only post-quantum age keys are allowed"),
      (if .sops.mac == null then "no MAC" else empty end)
  end'

if [ $# -eq 0 ]; then
  cd "$(git rev-parse --show-toplevel)"
  dir=$(mktemp -d)
  trap 'rm -rf "$dir"' EXIT
  # The staged content of each added or changed file: what is committed, not
  # what is in the working tree.
  git diff --cached --name-only --diff-filter=ACMR -z |
    git checkout-index --prefix="$dir/" -z --stdin
  gitleaks git --pre-commit --staged --redact --verbose --no-banner \
    --log-level warn || failed=1
elif [ $# -eq 1 ] && [ -d "$1" ]; then
  dir=$1
  (cd "$dir" && gitleaks dir --redact --verbose --no-banner --log-level warn .) ||
    failed=1
else
  echo "usage: check-secrets [<dir>]" >&2
  exit 2
fi

mapfile -d '' files < <(cd "$dir" && find . -path ./.git -prune -o -type f -printf '%P\0')

for f in "${files[@]}"; do
  file="$dir/$f"

  if grep -Eq 'AGE-SECRET-KEY-(PQ-)?1[0-9A-Z]{20,}' "$file"; then
    fail "$f" "holds an age private key"
  fi

  case "$f" in
    hosts/*/age.pub | secrets/keys/*.pub)
      if ! [[ "$(<"$file")" =~ ^age1pq1[0-9a-z]+$ ]]; then
        fail "$f" "should hold one post-quantum age public key (age1pq1...) and nothing else"
      fi
      ;;
    secrets/*/*)
      fail "$f" "only <name>.pub public keys belong in secrets/keys/"
      ;;
    secrets/*.json)
      if ! problems=$(jq -r "$sops_problems" "$file" 2>/dev/null); then
        fail "$f" "not valid JSON, so not encrypted with sops"
      fi
      while IFS= read -r problem; do
        [ -n "$problem" ] && fail "$f" "$problem"
      done <<<"$problems"
      ;;
    secrets/*)
      fail "$f" "only sops-encrypted <host>.json and people.json files belong in secrets/"
      ;;
  esac
done

if [ "$failed" -ne 0 ]; then
  cat >&2 <<'EOF'

check-secrets: found sensitive data in the clear; nothing was committed.
Edit secrets with `nix run .#secrets`, which keeps them encrypted. If gitleaks
flagged something that isn't a secret, put `gitleaks:allow` in a comment on
that line, or its fingerprint in .gitleaksignore.
EOF
  exit 1
fi
