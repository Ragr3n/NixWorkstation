# n-bootstrap-vm [--cluster <name>] [--node <node>] <name>: makes a VM and installs it.
#   On Proxmox when hosts/<name> sets workstation.proxmox-guest.enable (proxmox-vm.sh).
#   On libvirt when this machine sets workstation.virtualisation.vms.<name> (libvirt-vm.sh).

fail() { echo "bootstrap-vm: $*" >&2; exit 1; }
usage="usage: n-bootstrap-vm [--cluster <name>] [--node <node>] <name>"

cd "$(git rev-parse --show-toplevel)"

args=("$@") name="" proxmoxOnly=""
while [ $# -gt 0 ]; do
  case $1 in
    -h | --help) echo "$usage"; exit 0 ;;
    --cluster | --node) [ $# -ge 2 ] || fail "$usage"; proxmoxOnly=$1; shift 2 ;;
    --cluster=* | --node=*) proxmoxOnly=${1%%=*}; shift ;;
    -*) shift ;;
    *) [ -z "$name" ] || fail "$usage"; name=$1; shift ;;
  esac
done
[ -n "$name" ] || fail "$usage"
[[ $name =~ ^[A-Za-z0-9_.-]+$ ]] || fail "VM names are letters, digits, '.', '_' and '-'"

evaluate() { nix --option warn-dirty false eval "$@"; }
this=$(uname -n)

proxmox=false libvirt=false
if [ -d "hosts/$name" ]; then
  proxmox=$(evaluate ".#nixosConfigurations.$name.config.workstation.proxmox-guest.enable")
fi
if [ -d "hosts/$this" ]; then
  libvirt=$(evaluate ".#nixosConfigurations.$this.config.workstation.virtualisation.vms" \
    --apply "vms: vms ? \"$name\"")
fi

case $proxmox/$libvirt in
  true/true) fail "$name is both a Proxmox VM (hosts/$name) and a libvirt VM (hosts/$this); keep one" ;;
  true/false) exec proxmox-vm "${args[@]}" ;;
  false/true)
    [ -z "$proxmoxOnly" ] || fail "$proxmoxOnly is for Proxmox VMs; $name is a libvirt VM"
    exec libvirt-vm "$name" ;;
  *) fail "no VM called $name here: set workstation.proxmox-guest.enable in hosts/$name for Proxmox," \
    "or for libvirt add workstation.virtualisation.vms.$name to the machine that runs it and run this there" ;;
esac
