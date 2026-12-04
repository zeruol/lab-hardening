# Kiểm chứng Buổi 5 (B5-01 → B5-04) — kiểm thử sau khắc phục, 04/12/2026

Mô hình kẻ tấn công: tài khoản cục bộ không đặc quyền `tester`. Các ca `deny` chạy THẬT bằng `sudo -u tester`.

| Mã | Phạm vi | S1 (phải FAIL) | S2 (phải PASS) | Bằng chứng |
|---|---|---|---|---|
| B5-01 | SVC: TC-01 → 08 | 0/8 đạt | 8/8 đạt | 1, 2, 4, 5 |
| B5-02 | FS: TC-09 → 14 | 0/6 đạt | 6/6 đạt | 1, 2, 4, 5 |
| B5-03 | UPD: TC-15 → 20 | 1/6 đạt (TC-20: S1 chưa cài kernel mới nên KSTA=1) | 6/6 đạt | 1, 2, 4, 5 |
| — | lpe-check LPE-01 → 06 | 5/6 (LPE-06: sudo, polkit, libc6, kernel còn bản vá chờ) | 6/6 | 1, 2, 5 |
| B5-04 | Vận hành: HTTP, journal, sudo -l, Lynis | — | nginx 20/20 (TB 0,519 ms), labapp 20/20 (TB 1,282 ms); 5 lỗi journal không liên quan; tester chỉ còn 4 lệnh NOPASSWD mặc định của Mint; Lynis 58 → 59, cảnh báo 2 → 1 | 3, 6 |

Tổng posttest: S1 1/20 → S2 20/20. Lỗi đếm đôi của posttest (bản đầu) đã sửa ở commit 61ed901, S1 chạy lại (commit c76fdbb).

Kiểm chứng do Claude thực hiện theo yêu cầu của nhóm; ảnh 1–3 dựng từ tệp bằng chứng trong kho (commit e75b8e1), ảnh 4–6 là ảnh chụp lúc thực hành.
