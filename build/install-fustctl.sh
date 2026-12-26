#!/usr/bin/env bash
# ใส่ fustctl เข้า fustos.img ที่มีอยู่ (ต้องปิด VM ก่อน)
# ใช้: sudo bash install-fustctl.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
BIN="$HERE/fustctl.bin"
IMG="/home/lamer/fustos/fustos.img"
MNT="/mnt/fustos"
LOOP=""

[[ "$EUID" -eq 0 ]] || { echo "ต้องรันด้วย sudo" >&2; exit 1; }
[[ -x "$BIN" ]] || { echo "ไม่พบ $BIN (แตก zip ให้ครบก่อน)" >&2; exit 1; }
[[ -f "$IMG" ]] || { echo "ไม่พบ $IMG" >&2; exit 1; }
if pgrep -f qemu-system-x86_64 >/dev/null; then
    echo "QEMU ยังทำงานอยู่ ปิด VM ก่อน" >&2
    exit 1
fi

cleanup() {
    set +e
    mountpoint -q "$MNT" && umount "$MNT"
    [[ -n "$LOOP" ]] && losetup -d "$LOOP"
}
trap cleanup EXIT

LOOP="$(losetup -Pf --show "$IMG")"
mkdir -p "$MNT"
mount "${LOOP}p2" "$MNT"
install -o root -g root -m 0755 "$BIN" "$MNT/usr/bin/fustctl"
echo "==> ติดตั้ง fustctl ลง image แล้ว"
