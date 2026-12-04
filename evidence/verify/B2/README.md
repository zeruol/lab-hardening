# Kiểm chứng Buổi 2 (B2-01 → B2-07) — 04/12/2026

Chạy thử trên VM riêng **LAB-TEST** (import từ OVA S0, IP 192.168.59.130) và đối chứng trên VM chính ở S0 (chỉ đọc).

| Mã | Tiêu chí đạt | Bằng chứng | Kết quả |
|---|---|---|---|
| B2-01 | seed SVC gieo đủ 7 lỗi, labapp + vsftpd active | 2, 3 | ĐẠT |
| B2-02 | 7 lệnh kiểm SVC: FAIL cả 7 sau seed, PASS cả 7 ở S0 | 3, 5, 6, 7 | ĐẠT (sau sửa SVC-06) |
| B2-03 | seed FS gieo 6 lỗi, FS-05 đối chứng không gieo | 2, 3 | ĐẠT |
| B2-04 | 7 lệnh kiểm FS: FS-01..04,06,07 FAIL sau seed; FS-05 PASS; S0 PASS cả 7 | 3, 5, 6, 7 | ĐẠT (sau sửa FS-04, FS-07) |
| B2-05 | seed UPD gieo 4 lỗi (01,02,03,05) | 2, 3 | ĐẠT |
| B2-06 | 7 lệnh kiểm UPD; tệp cờ UPD-01 xác nhận trên Mint | 3, 4, 7 | ĐẠT |
| B2-07 | seed.sh + audit.sh đủ 21 mục; vòng S0 → seed → audit chạy trọn | 3, 6, 7 | ĐẠT |

## Kết quả tổng
| Trạng thái | ĐẠT | KHÔNG ĐẠT | Ghi chú |
|---|---|---|---|
| S0 (VM chính) | 19 | 2 | UPD-01 (Mint mặc định tắt cập nhật tự động), UPD-04 (còn gói chờ cập nhật) — trạng thái thật |
| S1 (LAB-TEST sau seed) | 3 | 18 | 17 lỗi gieo đều bị phát hiện; FS-05 đối chứng PASS; UPD-06, UPD-07 PASS (trạng thái thật) |

## Báo động giả phát hiện khi chạy thử và cách sửa (commit d415ec7)
- **SVC-06**: Mint cấp sẵn NOPASSWD cho mọi user với `mintdrivers-*`, `mint-refresh-cache`, `/usr/lib/linuxmint/mintUpdate/dpkg_lock_check.sh` → loại trừ khỏi kiểm.
- **FS-04**: `/tmp/mintUpdate` (777, của Update Manager) → bỏ qua thư mục con trong /tmp, /var/tmp, /dev/shm; ghi nhận như phát hiện phụ.
- **FS-07**: `/bin/sh` là symlink (stat hiện 777) → dùng `stat -L`.
- **UPD-01**: tệp cờ xác nhận là `/var/lib/linuxmint/mintupdate-automatic-upgrades-enabled`.

Kiểm chứng do Claude thực hiện theo yêu cầu của nhóm; ảnh terminal là ảnh chụp trong lúc thực hành.
