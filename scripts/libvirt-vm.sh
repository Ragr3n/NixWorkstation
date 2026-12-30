# libvirt-vm <name>: makes this machine's workstation.virtualisation.vms.<name> with virt-install.
# Run by n-bootstrap-vm.
#   No iso: the VM is hosts/<name>. It boots the host's installer, which wipes the disk, installs the
#     host, asks on the VM's screen for each user's password and reboots into the system.
#   iso: the VM boots that ISO, to install by hand.

fail() { echo "bootstrap-vm: $*" >&2; exit 1; }

[ $# -eq 1 ] || fail "usage: n-bootstrap-vm <name>"
name=$1
[[ $name =~ ^[A-Za-z0-9_.-]+$ ]] || fail "VM names are letters, digits, '.', '_' and '-'"

cd "$(git rev-parse --show-toplevel)"
export LIBVIRT_DEFAULT_URI=qemu:///system
virsh uri >/dev/null 2>&1 ||
  fail "can't reach libvirt; run this on the machine that runs the VMs (workstation.virtualisation)"

this=$(uname -n)
vm=$(nix --option warn-dirty false eval --json ".#nixosConfigurations.$this.config.workstation.virtualisation.vms" \
  --apply "vms: vms.\"$name\" or null")
[ "$vm" != null ] || fail "no workstation.virtualisation.vms.$name in hosts/$this"
get() { jq -r "$1" <<<"$vm"; }

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

iso=$(get '.iso // empty') installer=""
if [ -z "$iso" ]; then
  installer=yes
  disk=$(nix --option warn-dirty false eval --raw ".#nixosConfigurations.$name.config.disko.devices.disk" \
    --apply 'd: d.main.device or ""')
  [ "$disk" = /dev/vda ] ||
    fail "hosts/$name/disko.nix must put disk 'main' on /dev/vda, libvirt's VirtIO disk, not '${disk:-nothing}'"
  echo "bootstrap-vm: building $name's installer" >&2
  # The link keeps the ISO from being garbage-collected until the install is done
  nix --option warn-dirty false build --out-link "$tmp/installer" \
    ".#nixosConfigurations.$name.config.system.build.vmInstaller"
  iso=$(readlink -f "$tmp"/installer/iso/*.iso)
fi
[ -r "$iso" ] || fail "can't read $iso"

if virsh dominfo "$name" >/dev/null 2>&1; then
  read -rp "A VM called $name exists. Replace it? This deletes its disk. [y/N] " answer
  [[ $answer == [yY]* ]] || exit 1
  virsh destroy "$name" >/dev/null 2>&1 || true
  virsh undefine "$name" --nvram --tpm --remove-all-storage
fi

sb=no
[ "$(get .secureBoot)" != true ] || sb=yes
args=(
  --name "$name"
  --memory "$(get .memory)"
  --vcpus "$(get .cores)"
  --os-variant "$(get .osVariant)"
  --boot "uefi,firmware.feature0.name=secure-boot,firmware.feature0.enabled=$sb,firmware.feature1.name=enrolled-keys,firmware.feature1.enabled=$sb"
  --cdrom "$iso"
  --disk "path=/var/lib/libvirt/images/$name.qcow2,size=$(get .diskSize),format=qcow2,bus=virtio,discard=unmap"
  --network "network=default,model=virtio"
)
if [ "$(get .gl)" = true ]; then
  args+=(--graphics "spice,listen=none,gl.enable=yes" --video "virtio,accel3d=yes")
else
  args+=(--graphics "spice,listen=none" --video virtio)
fi
while read -r extra; do
  args+=(--disk "$extra,device=cdrom")
done < <(get '.extraIsos[]')

# --wait -1: virt-install restarts the VM without the installer once the install reboots it
if [ -n "${WAYLAND_DISPLAY:-}${DISPLAY:-}" ]; then
  args+=(--autoconsole graphical --wait -1)
else
  echo "bootstrap-vm: watch the install${installer:+, and type the passwords,} with: vm $name (on another TTY)" >&2
  args+=(--noautoconsole --wait -1)
fi
exec virt-install "${args[@]}"
