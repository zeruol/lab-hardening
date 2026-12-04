# Nhật ký thay đổi trên VM chính (lab-mint)

Mỗi dòng: thời điểm · người · snapshot/giai đoạn · lệnh hoặc script · kết quả.

| Thời điểm | Người | Giai đoạn | Thay đổi | Kết quả |
|---|---|---|---|---|
| 2026-12-04 | TV1 | S0 | Cài Mint 22.3, gói B1-01, user labadmin/tester/tv1-3, `/etc/lab-vm-marker`; chụp S0-CleanInstall; xuất OVA | OK |
| 2026-12-04 13:46 | TV1 | S0→S1 | sudo scripts/seed.sh all | OK – labapp, vsftpd active |
| 2026-12-04 20:42 | TV1 | S1→S2 | harden-svc.sh (user tv1) | OK – exposure 9.6→1.4, labapp restart <1s |
| 2026-12-04 20:51 | TV3 | S1→S2 | harden-upd.sh lần 1 (user tv3) – chạy trước harden-fs, dừng ở full-upgrade do khoá dpkg (apt khác đang chạy) | Lỗi, không ảnh hưởng |
| 2026-12-04 20:52 | TV2 | S1→S2 | harden-fs.sh (user tv2) | OK – không gián đoạn |
| 2026-12-04 20:55 | TV3 | S1→S2 | harden-upd.sh lần 2 (user tv3), full-upgrade 20:55–21:06 | OK – KSTA=3 |
| 2026-12-04 21:32 | TV3 | S1→S2 | reboot nạp kernel 7.0.0-44 | OK – labapp gián đoạn 37s |
| 2026-12-04 21:35 | TV1 | S2 | audit.sh after 21/0, diff_hardening.txt | OK |
