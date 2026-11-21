#!/usr/bin/env bash
# Build the Rocky Linux reference VM with an unattended Kickstart install.
# Needs: qemu-system-x86_64, qemu-img, genisoimage, isoinfo, access to /dev/kvm.
set -Eeuo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
root=$(cd "$here/../../.." && pwd)
vm=$root/.vm
iso=${OSSEC_ROCKY_ISO:-$vm/iso/Rocky-10.2-x86_64-minimal.iso}
base=$vm/images/rocky-base.qcow2
build=$vm/build/rocky
lab_password=${OSSEC_VM_PASSWORD:-Lab-Demo-42!}

[[ -f $iso ]] || { echo "ISO not found: $iso" >&2; exit 1; }
[[ ! -e $base ]] || { echo "$base already exists; remove it to rebuild" >&2; exit 1; }
mkdir -p "$vm/images" "$vm/ssh" "$build"

[[ -f $vm/ssh/id_ed25519 ]] || ssh-keygen -q -t ed25519 -N '' -C ossec-lab -f "$vm/ssh/id_ed25519"
hash=$(openssl passwd -6 "$lab_password")
pub=$(<"$vm/ssh/id_ed25519.pub")
sed -e "s|@PASSWORD_HASH@|$hash|" -e "s|@SSH_PUBKEY@|$pub|" \
  "$here/rocky-kickstart.cfg.in" >"$build/ks.cfg"
genisoimage -quiet -output "$build/seed.iso" -volid OSSEC_KS -joliet -rock "$build/ks.cfg"

isoinfo -i "$iso" -R -x /images/pxeboot/vmlinuz >"$build/vmlinuz"
isoinfo -i "$iso" -R -x /images/pxeboot/initrd.img >"$build/initrd.img"

qemu-img create -q -f qcow2 "$base.partial" 20G
echo "Installing Rocky Linux; serial log: $build/install.log"
qemu-system-x86_64 -enable-kvm -cpu host -smp 4 -m 4096 \
  -drive file="$base.partial",if=virtio,format=qcow2 \
  -drive file="$iso",media=cdrom,readonly=on \
  -drive file="$build/seed.iso",media=cdrom,readonly=on \
  -kernel "$build/vmlinuz" -initrd "$build/initrd.img" \
  -append 'inst.ks=cdrom:/ks.cfg inst.repo=cdrom console=ttyS0,115200' \
  -nic user,model=virtio-net-pci \
  -display none -serial "file:$build/install.log" -no-reboot
mv "$base.partial" "$base"
chmod a-w "$base"
echo "Done: $base"
