# Fust OS (Debian trixie)

Distro Linux ฐาน **Debian trixie (stable)** พร้อมเครื่องมือ CLI ที่เขียนด้วย Rust (`fustctl`)
สำหรับเครื่องเป้าหมาย MLLSE M2 Pro (Intel Pentium J3710, RAM 8GB, SSD 128–256GB)

> งานเก่าที่เป็นฐาน Fedora/Bazzite ถูกแยกและเก็บ archive ไว้ที่ tag `archive/fedora-fust-os` ใน repo [`premiumzint-alt/fust`](https://github.com/premiumzint-alt/fust) และ [`premiumzint-alt/fust-lite`](https://github.com/premiumzint-alt/fust-lite)

## โครงสร้างโปรเจกต์

- `build/` — สคริปต์สร้าง image และติดตั้ง `fustctl` (`fustos-build.sh`, `install-fustctl.sh`)
- `run/` — สคริปต์รัน VM ด้วย QEMU + KVM + OVMF (`fustos-run.sh`)
- `fustctl/` — เครื่องมือ CLI ภาษา Rust (`fustctl status`)
- `docs/HANDOFF.md` — เอกสารส่งต่อ สถานะปัจจุบัน และ gate G0–G6

ดูรายละเอียดเพิ่มเติมและขั้นตอนการทำงานได้ใน [`docs/HANDOFF.md`](docs/HANDOFF.md)
