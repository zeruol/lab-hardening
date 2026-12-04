# Kiểm chứng Buổi 3 (B3-01 → B3-09) — 04/12/2026

| Mã | Tiêu chí đạt | Bằng chứng | Kết quả |
|---|---|---|---|
| B3-01 | Seed trên VM chính, labapp + vsftpd active, snapshot S1-Misconfigured, ghi changelog | 1, 2, `changelog.md` | ĐẠT |
| B3-02 | `audit.sh before` trên VM chính: ĐẠT 3 / KHÔNG ĐẠT 18; SHA256SUMS kiểm OK; đã commit | 3, `evidence/before/` (commit 1abd324) | ĐẠT |
| B3-03 | Phiếu phát hiện SVC (7 mục) | `report/phieu-phat-hien.md` | ĐẠT |
| B3-04 | Phiếu phát hiện FS (6 mục + phát hiện phụ ~/.linuxmint 777) | `report/phieu-phat-hien.md` | ĐẠT |
| B3-05 | Phiếu phát hiện UPD (5 mục, gồm UPD-04: 533 gói) | `report/phieu-phat-hien.md` | ĐẠT |
| B3-06 | harden-svc.sh (PR #1) chạy trên LAB-TEST: labapp active, HTTP 200 | 4, 6 | ĐẠT — chờ TV3 merge PR #1 |
| B3-07 | harden-fs.sh (PR #2) chạy trên LAB-TEST, FS PASS | 4, 6 | ĐẠT — chờ TV1 merge PR #2 |
| B3-08 | harden-upd.sh (PR #3): full-upgrade, KSTA=3 → reboot → kernel 7.0.0-44 | 5, 6 | ĐẠT — chờ TV2 merge PR #3 |
| B3-09 | backup-config.sh: 9 tệp .orig + perms_before.txt, `sha256sum -c SHA256SUMS_orig` 10/10 OK | 3, `evidence/config/` | ĐẠT |

## Thử nghiệm gia cố trên LAB-TEST (trước khi chạy VM chính)
- Thứ tự harden-svc → harden-fs → harden-upd; labapp luôn trả HTTP 200 trong lúc chạy
- harden-upd: cập nhật ~10 phút (14:03 → 14:13), cài kernel mới → KSTA=3 → reboot
- Sau reboot: kernel 7.0.0-44-generic, `audit.sh after` **ĐẠT 21 / KHÔNG ĐẠT 0**, labapp tự khởi động, HTTP 200

Kiểm chứng do Claude thực hiện theo yêu cầu của nhóm; ảnh terminal là ảnh chụp trong lúc thực hành.
