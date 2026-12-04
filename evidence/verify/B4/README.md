# Kiểm chứng Buổi 4 (B4-01 → B4-05) — gia cố VM chính, 04/12/2026

| Mã | Tiêu chí đạt | Bằng chứng | Kết quả |
|---|---|---|---|
| B4-01 | harden-svc chạy bằng `tv1`; labapp chạy bằng `labapp`; exposure < 7; HTTP 200 | 1, 7 | ĐẠT — exposure 9.6 → 1.4 OK; restart < 1 s |
| B4-02 | harden-fs chạy bằng `tv2` sau harden-svc; quyền tệp đúng; HTTP 200 | 2 | ĐẠT — 0 s gián đoạn |
| B4-03 | harden-upd chạy bằng `tv3`; full-upgrade; reboot nạp kernel mới | 3, 4a, 4b, 5a | ĐẠT — 20:55:31→21:06:01; KSTA=3 → reboot → 7.0.0-44 |
| B4-04 | Tổng gián đoạn labapp < 60 s, đo từ mốc `@@` + journal | 5a, 7, `evidence/after/labapp_downtime_journal.txt` | ĐẠT — ~37 s (gần như toàn bộ do reboot) |
| B4-05 | `.hardened` + `diff -u` với `.orig`; audit after 21/0; commit; snapshot S2-Hardened | 5b, 6, 8, `evidence/config/diff_hardening.txt` (56 dòng) | ĐẠT (snapshot S2 do người dùng chụp trong VMware) |

## Sai lệch quy trình (ghi nhận trung thực)
- harden-upd lần 1 (tv3, 20:51:28) chạy **trước** harden-fs (tv2, 20:52:51), ngược thứ tự SVC → FS → UPD.
  Lần 1 dừng ở bước full-upgrade do khoá dpkg (một tiến trình apt khác đang chạy), các bước trước đó (bật noble-security, gỡ kho trusted, unhold, bật nâng cấp tự động) đã thực hiện.
  Hai script độc lập nên không gây ảnh hưởng kỹ thuật; harden-upd lần 2 chạy lúc 20:55:25 sau khi harden-fs xong. Đã ghi vào changelog.md.

Kiểm chứng do Claude thực hiện theo yêu cầu của nhóm; ảnh 6, 7 dựng từ tệp bằng chứng trong kho (commit 39f9c0f), các ảnh còn lại là ảnh chụp lúc thực hành.
