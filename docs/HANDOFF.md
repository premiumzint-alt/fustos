# Fust OS: เอกสารส่งต่อ (สถานะ 26 ธ.ค. 2026)

## 1. ภาพรวม
- เป้าหมาย: distro ของเราเอง ฐาน Debian trixie (stable) เครื่องมือเขียนด้วย Rust เริ่มจาก CLI
- เครื่องเป้าหมายจริง: MLLSE M2 Pro (Intel Pentium J3710 4 คอร์, RAM 8GB, SSD 128–256GB)
- การทดสอบ ณ ตอนนี้ทำใน VM (QEMU + KVM + OVMF) บนเครื่อง Linux ของผู้ใช้ (user: lamer)
- ตัดสินใจแล้ว: ทิ้งฐาน Fedora/Bazzite ทั้งหมด

## 2. สิ่งที่ยืนยันแล้ว (มีหลักฐาน)
- สร้าง rootfs ด้วย debootstrap trixie สำเร็จ
- image บูต UEFI ใน QEMU ได้ เข้า login ได้ kernel 6.12.x (deb13)
- เน็ตขึ้นเองหลังบูต (ตรวจแล้วในรอบ build ล่าสุด): IP 10.0.2.15, gateway 10.0.2.2, DNS 10.0.2.3 ผ่าน systemd-networkd และ systemd-resolved
- apt ดึงแพ็กเกจได้ทั้ง trixie และ trixie-security (ยืนยันจากผล apt-get update)
- unattended-upgrades 2.12 ติดตั้งแล้ว
- fustctl v0.1 ทำงานใน VM: แสดง hostname, kernel, uptime, CPU, memory, IP, gateway, DNS, failed units (ผลเป็นภาษาอังกฤษ)
- failed units = 0

## 3. สิ่งที่ยังไม่ยืนยัน / ค้าง
- ยังไม่ได้ทดสอบรีบูตแล้วเน็ตขึ้นเองอีกรอบ (ผู้ใช้เลือกข้ามไว้ก่อน)
- ping ไปภายนอกได้ 100% loss แม้ apt ใช้ได้ (ICMP ของ QEMU user networking น่าจะถูกกรอง ยังไม่ยืนยันสาเหตุ)
- ยังไม่ได้ตรวจว่า unattended-upgrades ทำงานจริงตามเวลา (ต้องทดสอบ dry-run)
- รหัส root เป็น fust-test (รหัสทดสอบ ยังไม่เปลี่ยน ผู้ใช้ยังไม่พร้อม)
- ยังไม่มี ISO และยังไม่เคยบูตบนเครื่อง J3710 จริง
- ผลเทสต์ cargo ของ fustctl บนเครื่องผู้ใช้ยังไม่ได้ยืนยัน ต้องรัน cargo test เอง
- มีไฟล์ค้างจากรอบเก่า: fustos-image.sh และ fustos.img.bak (ลบได้เมื่อยืนยันแล้ว)
- ก่อนหน้านี้มีข้ออ้างที่ไม่ถูกต้องหลายครั้ง (เช่น ตรวจ base image แล้ว) ให้ยึดเฉพาะผลที่มีหลักฐาน

## 4. โครงสร้างไฟล์บนเครื่องผู้ใช้
- /home/lamer/fustos/fustos.img       image ปัจจุบัน
- /home/lamer/fustos/fustos.img.bak   image รอบก่อน (ลบได้เมื่อไม่ต้องการ)
- /home/lamer/fustos/OVMF_VARS.fd     NVRAM ของ VM
- /home/lamer/fustos-build.sh         สคริปต์ build image ใหม่จากศูนย์ (ต้อง sudo, ปิด VM ก่อน)
- /home/lamer/fustos-run.sh           รัน VM
- /home/lamer/fustctl-v0.1/           fustctl.bin และ install-fustctl.sh

## 5. วิธีใช้งานปัจจุบัน
- build ใหม่: sudo bash /home/lamer/fustos-build.sh  (ปิด VM ก่อน)
- รัน VM: bash /home/lamer/fustos-run.sh
- ล็อกอิน root / fust-test
- ควบคุม QEMU: Ctrl+Alt+G ปล่อยเมาส์ Ctrl+Alt+F เต็มจอ

## 6. Workflow ที่แนะนำ (มี gate ทุกขั้น)
G0 จัด repo: git init ในโฟลเดอร์โปรเจกต์ ใส่ build, run, fustctl, docs ตามโครงใน zip นี้ ยืนยัน commit แรก
G1 build ซ้ำได้: รัน build script ใหม่ได้ผล "สำเร็จ" และ log ไม่มี ERROR ผ่าน shellcheck
G2 บูตได้: รัน VM แล้วเข้า login ได้ และ fustctl status แสดงผลครบ
G3 เน็ตถาวร: รีบูตหนึ่งรอบ แล้วเน็ตขึ้นเองโดยไม่แก้มือ (ยังค้าง ผู้ใช้ขอข้ามไว้ก่อน ให้ทำเมื่อผู้ใช้สั่ง)
G4 อัปเดตความปลอดภัย: apt-get update ไม่มี error และ unattended-upgrade --dry-run ทำงาน
G5 fustctl: cargo test ผ่าน, cargo build --release ได้ binary, glibc ไม่ใช้ musl
G6 เกณฑ์ปิด v0.1: ทุก gate ผ่านและมีหลักฐาน ก่อนเริ่มขั้นถัดไป

## 7. กติกาการทำงาน (สำคัญ)
- วางแผนก่อนเสมอ และรอให้ผู้ใช้ยืนยันก่อนแก้ไฟล์หรือเขียนโค้ด
- ตอบเป็นภาษาไทย ตรงไปตรงมา ไม่ชม ไม่ยืนยันผลที่ยังไม่ได้ตรวจ
- ทุกคำสั่งที่ให้ผู้ใช้รัน ต้องอยู่ในโค้ดบล็อก และบอกชัดว่ารันใน "เทอร์มินัลเครื่องจริง" หรือ "ใน VM"
- ห้ามลบไฟล์ใน /home/lamer โดยไม่ได้รับอนุมัติ
- ไม่ใช้ chown -R กับโฟลเดอร์ rootfs
- ผู้ใช้ไม่ได้ขอให้เปลี่ยนรหัสตอนนี้ อย่าเปลี่ยนเอง

## 8. ขั้นถัดไปหลังปิด v0.1
1. ทดสอบบนเครื่อง J3710 จริงผ่าน USB (ต้องตรวจ firmware 64-bit ก่อน)
2. วัด RAM จริงหลังบูต แทนค่าประมาณเดิม
3. ตัดสินใจ desktop เบา (ยังเป็น CLI)
4. สร้าง ISO ด้วย live-build
5. เครื่องมือ Rust ตัวที่สอง (ตามความต้องการของผู้ใช้)
