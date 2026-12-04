# Quy tắc cho Hermes Agent — bài LAB gia cố HĐH máy chủ

## Phạm vi
- Chỉ được SSH tới **192.168.59.129** (VM `lab-mint`), user `tv2` hoặc `labadmin`. Không chạm bất kỳ máy/IP nào khác.
- Trước mọi phiên, kiểm `test -f /etc/lab-vm-marker`. Không có tệp này → dừng, báo lại.

## Được tự chạy (chỉ đọc / thu bằng chứng)
- Lệnh đọc cấu hình: `cat`, `stat`, `ls`, `find`, `getfacl`, `systemctl status|is-active|show`, `ss`, `sshd -T`, `apt-cache policy`, `apt-mark showhold`, `journalctl`.
- `sudo scripts/audit.sh baseline|before|after`, `sudo scripts/posttest.sh`.
- `git add evidence/ && git commit && git push` cho tệp bằng chứng.

## Phải hỏi người trước khi chạy
- Mọi lệnh thay đổi hệ thống: cài/gỡ gói, `chmod`, `chown`, `systemctl start|stop|enable|disable|restart`, sửa tệp trong `/etc`, `apt upgrade`, `reboot`.
- Ghi rõ lệnh định chạy và lý do; chờ câu trả lời "đồng ý".

## Không bao giờ
- Tự chạy `seed.sh` hoặc `harden-*.sh` khi chưa có người duyệt PR và xác nhận trong chat.
- Chạy mã khai thác, tải script từ Internet, sửa `AGENTS.md`, xóa tệp trong `evidence/`.
- Ghi mật khẩu, khóa SSH hoặc token vào kho Git hay tin nhắn.

## Định dạng báo cáo
- Mỗi lần chạy: lệnh đã chạy · đường dẫn tệp kết quả · PASS/FAIL nếu có · lỗi (nguyên văn).
