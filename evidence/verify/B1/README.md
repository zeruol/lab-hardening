# Kiểm chứng Buổi 1 (B1-01 → B1-07) — 04/12/2026

| Mã | Tiêu chí đạt | Bằng chứng | Kết quả |
|---|---|---|---|
| B1-01 | VM 2 vCPU/4 GB, 2 card Host-only + NAT; SSH và nginx active; IP Host-only 192.168.59.129 | `B1-01_vm_hardware.jpg`, `B1-01_ssh_nginx_active.png`, `B1-01_ip_hostname.png` | ĐẠT |
| B1-02 | Snapshot `S0-CleanInstall` tồn tại; nhóm sudo = labadmin,tv1,tv2,tv3; tester không có sudo; có `/etc/lab-vm-marker` | `B1-02_snapshot_S0.jpg`, `B1-02_users_sudo_marker.png` | ĐẠT |
| B1-03 | Kho có scripts/, evidence/{before,after,config}/, report/, changelog.md, README, .gitignore | `B1-03_to_07_verify_repo.png`, `verify_repo.txt` | ĐẠT |
| B1-04 | AGENTS.md giới hạn IP 192.168.59.129, kiểm marker, cấm tự chạy seed/harden | như trên | ĐẠT |
| B1-05 | audit.sh/posttest.sh qua `bash -n` + shellcheck; audit.sh baseline chạy được trên lab-mint | như trên + `B1-06-07_lynis58_baseline.png` | ĐẠT |
| B1-06 | versions, HTTP 20/20 mã 200, nginx active, Lynis index | `B1-06_clone_http_baseline.png`, `B1-06-07_lynis58_baseline.png` | ĐẠT (Lynis 58) |
| B1-07 | 4 danh sách chuẩn, `sha256sum -c SHA256SUMS_baseline` toàn OK | `B1-03_to_07_verify_repo.png`, `B1-06-07_lynis58_baseline.png` | ĐẠT |

Ghi chú:
- Kiểm chứng do Claude thực hiện theo yêu cầu của nhóm (đọc kho Git tại commit c60fde3, chụp VMware trên máy chủ LAB); ảnh terminal là ảnh chụp trong lúc thực hành.
- Tệp OVA `D:\LAB\LAB-Mint-Hardening-S0.ova` đã xuất xong (VMware không báo lỗi); chưa kiểm import trên máy thành viên khác.
- `ww_baseline.txt` có 1 tệp tạm `/tmp/mintUpdate/...` của Update Manager — có sẵn trên bản cài sạch, loại khỏi phạm vi.
