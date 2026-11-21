#!/usr/bin/env bash
# Build the Arch Linux reference VM from the live ISO. Pacman is pinned to
# OSSEC_ARCH_SNAPSHOT (default: the date of the existing distro capture).
# Needs: qemu-system-x86_64, qemu-img, genisoimage, isoinfo, python3-pexpect,
# access to /dev/kvm.
set -Eeuo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=$(cd "$here/../../.." && pwd)
vm=$root/.vm
iso=${OSSEC_ARCH_ISO:-$vm/iso/archlinux-2026.11.01-x86_64.iso}
base=$vm/images/arch-base.qcow2
build=$vm/build/arch
snapshot=${OSSEC_ARCH_SNAPSHOT:-2026-11-09}
lab_password=${OSSEC_VM_PASSWORD:-Lab-Demo-42!}

[[ $snapshot =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || {
  echo "OSSEC_ARCH_SNAPSHOT must have the form YYYY-MM-DD" >&2; exit 1;
}
[[ -f $iso ]] || { echo "ISO not found: $iso" >&2; exit 1; }
[[ ! -e $base ]] || { echo "$base already exists; remove it to rebuild" >&2; exit 1; }
mkdir -p "$vm/images" "$vm/ssh" "$build"

snapshot_url=https://archive.archlinux.org/repos/${snapshot//-//}
printf '%s\n' "$snapshot_url" >"$build/snapshot-url"
[[ -f $vm/ssh/id_ed25519 ]] || ssh-keygen -q -t ed25519 -N '' -C ossec-lab -f "$vm/ssh/id_ed25519"
hash=$(openssl passwd -6 "$lab_password")
pub=$(<"$vm/ssh/id_ed25519.pub")
sed -e "s|@PASSWORD_HASH@|$hash|" -e "s|@SSH_PUBKEY@|$pub|" \
  -e "s|@ARCH_SNAPSHOT_URL@|$snapshot_url|" \
  "$here/arch-bootstrap.sh.in" >"$build/arch-bootstrap.sh"
cp "$here/arch-download.sh" "$build/arch-download.sh"
genisoimage -quiet -output "$build/seed.iso" -volid OSSEC_ARCH -joliet -rock \
  "$build/arch-bootstrap.sh" "$build/arch-download.sh"

isoinfo -i "$iso" -R -x /arch/boot/x86_64/vmlinuz-linux >"$build/vmlinuz-linux"
isoinfo -i "$iso" -R -x /arch/boot/x86_64/initramfs-linux.img >"$build/initramfs-linux.img"
label=$(isoinfo -d -i "$iso" | sed -n 's/^Volume id: //p')
[[ -n $label ]] || { echo "Could not determine the Arch ISO volume label" >&2; exit 1; }

qemu-img create -q -f qcow2 "$base.partial" 20G
echo "Installing Arch Linux from snapshot $snapshot; serial log: $build/install.log"
python3 "$here/arch-console-install.py" qemu-system-x86_64 "$build/install.log" \
  -enable-kvm -cpu host -smp 4 -m 4096 \
  -drive file="$base.partial",if=virtio,format=qcow2 \
  -drive file="$iso",media=cdrom,readonly=on \
  -drive file="$build/seed.iso",media=cdrom,readonly=on \
  -kernel "$build/vmlinuz-linux" -initrd "$build/initramfs-linux.img" \
  -append "archisobasedir=arch archisolabel=$label console=ttyS0,115200" \
  -nic user,model=virtio-net-pci \
  -display none -monitor none -serial stdio -no-reboot
mv "$base.partial" "$base"
chmod a-w "$base"
echo "Done: $base"
