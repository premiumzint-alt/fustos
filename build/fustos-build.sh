#!/usr/bin/env bash
# สร้าง Fust OS image ใหม่จากศูนย์ (ปิด VM ก่อนรัน)
# ใช้: sudo bash fustos-build.sh
set -Eeuo pipefail

BASE="/home/lamer/fustos"
ROOTFS="$BASE/build/rootfs"
IMG="$BASE/fustos.img"
NEW="$BASE/fustos.img.new"
LOG="$BASE/build.log"
FUSTCTL="/home/lamer/fustctl-v0.1/fustctl.bin"
MNT="/mnt/fustos"
MIRROR="http://deb.debian.org/debian"
LOOP=""

die() { echo "ERROR: $*" >&2; exit 1; }

[[ "$EUID" -eq 0 ]] || die "ต้องรันด้วย sudo"
[[ -x "$FUSTCTL" ]] || die "ไม่พบ $FUSTCTL"
pgrep -f qemu-system-x86_64 >/dev/null && die "QEMU ยังทำงานอยู่ ปิด VM ก่อน"
for c in debootstrap parted mkfs.vfat mkfs.ext4 losetup; do
    command -v "$c" >/dev/null || die "ไม่พบคำสั่ง $c"
done
mkdir -p "$BASE" "$MNT"
(( $(df --output=avail -BG "$BASE" | tail -1 | tr -dc '0-9') >= 12 )) || die "พื้นที่ว่างไม่ถึง 12GB"

exec > >(tee "$LOG") 2>&1

unmount_all() {
    local m
    for m in dev/pts dev sys proc; do
        if mountpoint -q "$ROOTFS/$m"; then umount "$ROOTFS/$m"; fi
    done
    if mountpoint -q "$MNT"; then umount -R "$MNT"; fi
    if [[ -n "$LOOP" ]]; then losetup -d "$LOOP"; LOOP=""; fi
}
trap 'echo "ERROR: ล้มที่บรรทัด $LINENO (ดู $LOG)"' ERR
trap 'set +e; unmount_all' EXIT

mount_sys() {
    mount -t proc proc "$1/proc"
    mount -t sysfs sys "$1/sys"
    mount --bind /dev "$1/dev"
    mount --bind /dev/pts "$1/dev/pts"
}

# กันลบโฟลเดอร์ที่ยังมี mount ค้าง
if findmnt -rno TARGET | grep -q "^$BASE/build/"; then
    die "มี mount ค้างใน $BASE/build ให้รีบูตเครื่องก่อน"
fi
rm -rf --one-file-system "$BASE/build"
rm -f "$NEW"
mkdir -p "$ROOTFS"

echo "==> [1/4] debootstrap trixie"
debootstrap --variant=minbase trixie "$ROOTFS" "$MIRROR"

echo "==> [2/4] ติดตั้งแพ็กเกจ"
mount_sys "$ROOTFS"
cp --remove-destination "$(readlink -f /etc/resolv.conf)" "$ROOTFS/etc/resolv.conf"
# ใช้ DNS จริงของเครื่อง ไม่ใช่ 127.0.0.53
if [[ -f /run/systemd/resolve/resolv.conf ]]; then
    cp /run/systemd/resolve/resolv.conf "$ROOTFS/etc/resolv.conf"
fi
printf '#!/bin/sh\nexit 101\n' > "$ROOTFS/usr/sbin/policy-rc.d"
chmod +x "$ROOTFS/usr/sbin/policy-rc.d"
in_root() { chroot "$ROOTFS" env DEBIAN_FRONTEND=noninteractive "$@"; }
# แหล่งแพ็กเกจ: trixie + updates + security (แยกไฟล์ deb822)
rm -f "$ROOTFS/etc/apt/sources.list"
cat > "$ROOTFS/etc/apt/sources.list.d/debian.sources" <<'SRC'
Types: deb
URIs: http://deb.debian.org/debian
Suites: trixie trixie-updates
Components: main

Types: deb
URIs: http://deb.debian.org/debian-security
Suites: trixie-security
Components: main
SRC
in_root apt-get update
in_root apt-get install -y --no-install-recommends \
    linux-image-amd64 grub-efi-amd64 systemd-sysv \
    iproute2 iputils-ping ca-certificates unattended-upgrades
# ติดตั้งท้ายสุด เพราะจะเปลี่ยน resolv.conf
in_root apt-get install -y --no-install-recommends systemd-resolved

echo "==> [3/4] ตั้งค่าระบบ"
cat > "$ROOTFS/etc/apt/apt.conf.d/20auto-upgrades" <<'AUTO'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
AUTO
echo "fustos" > "$ROOTFS/etc/hostname"
printf '127.0.0.1 localhost\n127.0.1.1 fustos\n' > "$ROOTFS/etc/hosts"
echo "root:fust-test" | in_root chpasswd
printf '[Match]\nName=en*\n\n[Network]\nDHCP=yes\n' > "$ROOTFS/etc/systemd/network/20-wired.network"
in_root systemctl enable systemd-networkd systemd-resolved
# DNS มาจาก DHCP ผ่าน systemd-resolved
ln -sfn /run/systemd/resolve/resolv.conf "$ROOTFS/etc/resolv.conf"
printf 'LABEL=fustos-root / ext4 defaults 0 1\nLABEL=FUSTEFI /boot/efi vfat umask=0077 0 2\n' > "$ROOTFS/etc/fstab"
install -m 0755 "$FUSTCTL" "$ROOTFS/usr/bin/fustctl"
rm "$ROOTFS/usr/sbin/policy-rc.d"
in_root apt-get clean
unmount_all

echo "==> [4/4] สร้าง image"
truncate -s 8G "$NEW"
parted -s "$NEW" mklabel gpt \
    mkpart ESP fat32 1MiB 513MiB set 1 esp on \
    mkpart root ext4 513MiB 100%
LOOP="$(losetup -Pf --show "$NEW")"
mkfs.vfat -F32 -n FUSTEFI "${LOOP}p1"
mkfs.ext4 -q -L fustos-root "${LOOP}p2"
mount "${LOOP}p2" "$MNT"
mkdir -p "$MNT/boot/efi"
mount "${LOOP}p1" "$MNT/boot/efi"
cp -a "$ROOTFS/." "$MNT/"
mount_sys "$MNT"
chroot "$MNT" grub-install --target=x86_64-efi --efi-directory=/boot/efi --removable --no-nvram
chroot "$MNT" update-grub
sync
unmount_all

# สำรองตัวเก่าก่อนแทนที่
if [[ -f "$IMG" ]]; then mv -f "$IMG" "$IMG.bak"; fi
mv "$NEW" "$IMG"
chown lamer:lamer "$IMG"
echo "==> สำเร็จ: $IMG (ตัวเก่า: $IMG.bak)"
