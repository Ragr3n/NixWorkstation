# proxmox-vm [--cluster <name>] [--node <node>] <host>: makes a host's VM on its Proxmox cluster with
# nixmoxer. Run by n-bootstrap-vm.
# Cluster settings are in secrets/people.json (n-secrets people):
#   { "proxmox": { "<cluster>": { "host": "pve.lan:8006", "user": "nixmoxer@pve",
#       "token_name": "deploy", "token_value": "…", "verify_ssl": "1" } } }
# They reach nixmoxer as PROXMOX_* variables, never written to disk. Without them nixmoxer
# reads ~/.config/nixmoxer.conf.

fail() { echo "bootstrap-vm: $*" >&2; exit 1; }
usage="usage: n-bootstrap-vm [--cluster <name>] [--node <node>] <host>"

cd "$(git rev-parse --show-toplevel)"

cluster="" host="" args=()
while [ $# -gt 0 ]; do
  case $1 in
    --cluster) [ $# -ge 2 ] || fail "$usage"; cluster=$2; shift 2 ;;
    --cluster=*) cluster=${1#*=}; shift ;;
    --node) [ $# -ge 2 ] || fail "$usage"; args+=("$1" "$2"); shift 2 ;;
    -*) args+=("$1"); shift ;;
    *) [ -z "$host" ] || fail "$usage"; host=$1; args+=("$1"); shift ;;
  esac
done
[ -n "$host" ] || fail "$usage"
[ -d "hosts/$host" ] || fail "no host '$host' in hosts/"

file=secrets/people.json
if [ -e "$file" ] && jq -e 'has("proxmox")' "$file" >/dev/null; then
  mapfile -t clusters < <(jq -r '.proxmox | keys[]' "$file")
  if [ -z "$cluster" ]; then
    cluster=$(nix eval --raw ".#nixosConfigurations.$host.config.workstation.proxmox-guest.cluster" \
      --apply 'c: if c == null then "" else c')
  fi
  if [ -z "$cluster" ]; then
    [ ${#clusters[@]} -eq 1 ] ||
      fail "$host doesn't say which cluster: set workstation.proxmox-guest.cluster or pass --cluster; $file has: ${clusters[*]}"
    cluster=${clusters[0]}
  fi
  [[ $cluster =~ ^[A-Za-z0-9_.-]+$ ]] || fail "cluster names are letters, digits, '.', '_' and '-'"
  jq -e --arg c "$cluster" '.proxmox | has($c)' "$file" >/dev/null ||
    fail "no cluster '$cluster' in $file; it has: ${clusters[*]}"
  echo "bootstrap-vm: making $host on Proxmox cluster $cluster" >&2

  settings=$(sops decrypt --extract "[\"proxmox\"][\"$cluster\"]" "$file")
  while IFS=$'\t' read -r key value; do
    export "PROXMOX_${key^^}=$value"
  done < <(jq -r 'to_entries[] | select(.key | test("^[a-z_]+$"))
    | [.key, (.value | tostring)] | @tsv' <<<"$settings")
  unset settings
fi

exec nixmoxer --flake "${args[@]}"
