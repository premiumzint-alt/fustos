#!/usr/bin/env bash
# รัน VM ด้วย QEMU + UEFI (OVMF) + KVM
# หมายเหตุ: ไฟล์จริงบนเครื่อง lamer อาจแก้ไขเพิ่มแล้ว ให้ยึดไฟล์บนเครื่องเป็นหลัก
set -euo pipefail
IMG="/home/lamer/fustos/fustos.img"
OVMF_CODE="/usr/share/OVMF/OVMF_CODE_4M.fd"
OVMF_VARS_SRC="/usr/share/OVMF/OVMF_VARS_4M.fd"
VARS="/home/lamer/fustos/OVMF_VARS.fd"
[[ -f "$IMG" ]] || { echo "ไม่พบ $IMG" >&2; exit 1; }
[[ -f "$VARS" ]] || cp "$OVMF_VARS_SRC" "$VARS"
qemu-system-x86_64 \
    -enable-kvm -cpu host -machine q35 -smp 4 -m 4096 \
    -drive if=pflash,format=raw,readonly=on,file="$OVMF_CODE" \
    -drive if=pflash,format=raw,file="$VARS" \
    -drive file="$IMG",format=raw,if=virtio \
    -nic user,model=virtio-net-pci \
    -serial mon:stdio -display gtk,zoom-to-fit=on
