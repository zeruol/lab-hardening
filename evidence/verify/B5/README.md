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


## Góc nhìn kẻ tấn công (bổ sung, chạy bằng tester)

| Bằng chứng | Nội dung |
|---|---|
| 8_attacker_enum_S1_7duong.png | attacker-enum.sh S1: 7 đường leo thang lộ ra |
| 9_poc_S1_euid0_root.png | poc-lpe.sh S1: lab-find -exec id = euid=0(root) |
| 10, 11_attacker_enum_S2*.png | attacker-enum.sh S2: 0 đường; poc-lpe.sh S2 bị chặn |
| 12_goc_nhin_ke_tan_cong_7_0.png | Bảng đối chiếu 7 → 0 (dựng từ 2 lần chạy) |

Mô hình kẻ tấn công: tester (không sudo). PoC chỉ chạy trên S1, lệnh root duy nhất là `id`, không khai thác thật; snapshot S1 được khôi phục sau khi chụp.
