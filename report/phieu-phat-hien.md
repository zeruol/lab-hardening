# Phiếu phát hiện — nguy cơ leo thang đặc quyền cục bộ, VM `lab-mint` (Linux Mint 22.3, snapshot S1-Misconfigured)

- Thời điểm rà soát: 04/12/2026, `sudo scripts/audit.sh before` (commit `1abd324`)
- Kết quả tổng: **ĐẠT 3 / KHÔNG ĐẠT 18** trên 21 mục — 17 lỗi gieo cố ý đều bị phát hiện + 1 trạng thái thật (UPD-04) + 1 phát hiện phụ (FS-04, thư mục do Mint tạo)
- Mỗi tệp bằng chứng `evidence/before/<MÃ>.txt` mở đầu bằng dòng `host | date | user`; toàn vẹn kiểm bằng `sha256sum -c evidence/before/SHA256SUMS`
- Mô hình kẻ tấn công: tài khoản cục bộ không đặc quyền `tester`. Kết quả sau gia cố (S2): audit 21/21, posttest 20/20, lpe-check 6/6 — 7/7 đường leo thang đã đóng.
- Thang mức độ: **Cao** = có thể dẫn tới chiếm quyền root hoặc lộ bí mật hệ thống · **Trung bình** = mở rộng bề mặt tấn công / làm yếu phòng thủ · **Thấp** = ảnh hưởng quản trị, khó khai thác trực tiếp

## Tóm tắt

| Mã | Phát hiện | Mức độ | Đường leo thang (báo cáo mục 5.1) | MITRE ATT&CK | Người lập | Người kiểm | S2 |
|---|---|---|---|---|---|---|---|
| SVC-01 | labapp chạy bằng root | Cao | khuếch đại 2, 3 | — | TV1 | TV3 | Đã khắc phục |
| SVC-02 | Tệp unit labapp.service quyền 666 | Cao | 2 (trực tiếp) | T1543.002 | TV1 | TV3 | Đã khắc phục |
| SVC-03 | Script ExecStart 777, chủ sở hữu tester | Cao | 3 (trực tiếp) | T1574 | TV1 | TV3 | Đã khắc phục |
| SVC-04 | labapp không cô lập, exposure 9.6 UNSAFE | Trung bình | khuếch đại | — | TV1 | TV3 | Đã khắc phục |
| SVC-05 | SSH cho phép root đăng nhập | Trung bình | ngoài phạm vi (từ xa) | T1078.003 | TV1 | TV3 | Đã khắc phục |
| SVC-06 | tester được `sudo systemctl` không mật khẩu | Cao | 1 (trực tiếp) | T1548.003 | TV1 | TV3 | Đã khắc phục |
| SVC-07 | vsftpd bật, anonymous, nghe cổng 21 | Trung bình | ngoài phạm vi (từ xa) | — | TV1 | TV3 | Đã khắc phục |
| FS-01 | /etc/shadow quyền 644 | Cao | 6 (gián tiếp) | T1003.008 | TV2 | TV1 | Đã khắc phục |
| FS-02 | config.env chứa mật khẩu, quyền 644 | Trung bình | lộ mật khẩu ứng dụng | T1552.001 | TV2 | TV1 | Đã khắc phục |
| FS-03 | Tệp SUID lạ /usr/local/bin/lab-find | Cao | 4 (trực tiếp) | T1548.001 | TV2 | TV1 | Đã khắc phục |
| FS-04 | /srv/share 777 không sticky; + 2 thư mục 777 của Mint trong /home | Trung bình | — | — | TV2 | TV1 | Đã khắc phục |
| FS-06 | Tệp mồ côi UID/GID 4242 | Thấp | — | — | TV2 | TV1 | Đã khắc phục |
| FS-07 | Script cron chạy bằng root nhưng 777 | Cao | 5 (trực tiếp) | T1053.003 | TV2 | TV1 | Đã khắc phục |
| UPD-01 | Nâng cấp tự động của Mint đang tắt | Trung bình | 7 (gián tiếp) | T1068 | TV3 | TV2 | Đã khắc phục |
| UPD-02 | Kho noble-security bị vô hiệu | Cao | 7 (gián tiếp) | T1068 | TV3 | TV2 | Đã khắc phục |
| UPD-03 | Kho cục bộ `[trusted=yes]` bỏ kiểm chữ ký | Cao | 7 (gián tiếp) | T1195 | TV3 | TV2 | Đã khắc phục |
| UPD-04 | 533 gói chờ cập nhật | Cao | 7 (gián tiếp) | T1068 | TV3 | TV2 | Đã khắc phục |
| UPD-05 | openssl, libssl3t64 bị hold | Cao | 7 (gián tiếp) | T1068 | TV3 | TV2 | Đã khắc phục |

Các mục ĐẠT ở S1: FS-05 (đối chứng /tmp, /var/tmp 1777), UPD-06 (KSTA=1), UPD-07 (lần nâng cấp gần nhất 0 ngày).

---

## Nhóm SVC — quyền dịch vụ (B3-03)

### SVC-01 · Dịch vụ chạy bằng root — **Cao**
- **Bằng chứng** (`SVC-01.txt`): `User= trong unit: 'root' | tiến trình PID 3132 chạy bằng: root`
- **Rủi ro:** mọi lỗi trong ứng dụng web (đọc tệp tùy ý, thực thi lệnh) đều diễn ra với toàn quyền root; vi phạm nguyên tắc đặc quyền tối thiểu.
- **Khuyến nghị:** tạo tài khoản hệ thống riêng `labapp` (shell nologin), đặt `User=labapp`, `Group=labapp`.

### SVC-02 · Tệp unit ai cũng ghi được — **Cao**
- **Bằng chứng** (`SVC-02.txt`): `-rw-rw-rw- 666 root:root /etc/systemd/system/labapp.service`
- **Rủi ro:** người dùng thường sửa được `ExecStart=`/`User=`; lần khởi động lại kế tiếp systemd sẽ thực thi nội dung đó bằng root.
- **Khuyến nghị:** `chown root:root`, `chmod 0644`.

### SVC-03 · Chương trình dịch vụ do người dùng thường kiểm soát — **Cao**
- **Bằng chứng** (`SVC-03.txt`): `-rwxrwxrwx 777 tester:tester /opt/labapp/run.sh`
- **Rủi ro:** tester (và mọi người dùng) thay được mã mà dịch vụ root chạy → leo thang đặc quyền gián tiếp.
- **Khuyến nghị:** run.sh và /opt/labapp thuộc `root:root`, quyền `0755`.

### SVC-04 · Dịch vụ không được cô lập — **Trung bình**
- **Bằng chứng** (`SVC-04.txt`): `Overall exposure level for labapp.service: 9.6 UNSAFE` (systemd-analyze security), không có SystemCallFilter, ProtectSystem, NoNewPrivileges, UMask…
- **Rủi ro:** nếu ứng dụng bị chiếm, kẻ tấn công có toàn bộ hệ thống tệp, mọi capability và lời gọi hệ thống.
- **Khuyến nghị:** thêm `ProtectSystem=strict`, `ReadWritePaths=/var/log/labapp`, `NoNewPrivileges=yes`, `CapabilityBoundingSet=` rỗng, `SystemCallFilter=@system-service`… Mục tiêu exposure < 7.

### SVC-05 · SSH cho phép root đăng nhập — **Trung bình**
- **Bằng chứng** (`SVC-05.txt`): `sshd -T: permitrootlogin yes`, tệp `/etc/ssh/sshd_config.d/00-lab-seed.conf`
- **Rủi ro:** mở đường dò mật khẩu trực tiếp vào tài khoản có quyền cao nhất, mất khả năng truy vết ai đăng nhập. (Mức Trung bình vì tài khoản root trên Mint đang bị khóa mật khẩu.)
- **Khuyến nghị:** xóa tệp seed, đặt `PermitRootLogin no`, kiểm `sshd -t` rồi `systemctl reload ssh`.

### SVC-06 · Người dùng thường điều khiển systemd bằng quyền root — **Cao**
- **Bằng chứng** (`SVC-06.txt`): `(root) NOPASSWD: /usr/bin/systemctl` (4 dòng NOPASSWD còn lại là công cụ Mint cấp sẵn cho mọi user, đã loại trừ)
- **Rủi ro:** `systemctl` chạy bằng root cho phép dừng/khởi động/sửa dịch vụ tùy ý — tương đương có quyền root.
- **Khuyến nghị:** xóa `/etc/sudoers.d/90-lab-tester`, kiểm `visudo -c`.

### SVC-07 · Dịch vụ thừa vsftpd, cho phép anonymous — **Trung bình**
- **Bằng chứng** (`SVC-07.txt`): `vsftpd.service` bật thêm so với `svc_baseline.txt`; đang nghe `*:21`
- **Rủi ro:** FTP truyền thông tin đăng nhập dạng rõ, anonymous cho phép truy cập không xác thực; tăng bề mặt tấn công mà máy chủ không cần.
- **Khuyến nghị:** `systemctl disable --now vsftpd` và `systemctl mask vsftpd`.

---

## Nhóm FS — quyền tệp/thư mục (B3-04)

### FS-01 · /etc/shadow ai cũng đọc được — **Cao**
- **Bằng chứng** (`FS-01.txt`): `-rw-r--r-- 644 root:shadow /etc/shadow`
- **Rủi ro:** mọi người dùng đọc được băm mật khẩu của toàn bộ tài khoản → bẻ khóa ngoại tuyến.
- **Khuyến nghị:** `chown root:shadow`, `chmod 0640` (mặc định Ubuntu/Mint).

### FS-02 · Tệp bí mật của ứng dụng ai cũng đọc được — **Trung bình**
- **Bằng chứng** (`FS-02.txt`): `-rw-r--r-- 644 root:root /opt/labapp/config.env` (chứa `DB_PASSWORD`)
- **Rủi ro:** lộ thông tin đăng nhập cơ sở dữ liệu cho mọi tài khoản cục bộ.
- **Khuyến nghị:** `chown root:labapp`, `chmod 0640` (chỉ dịch vụ đọc).

### FS-03 · Tệp SUID ngoài danh sách chuẩn — **Cao**
- **Bằng chứng** (`FS-03.txt`): `-rwsr-xr-x 4755 root:root /usr/local/bin/lab-find` — không có trong `suid_baseline.txt` (19 tệp)
- **Rủi ro:** `find` có tham số thực thi lệnh; khi mang SUID root, người dùng thường có thể chạy lệnh với quyền root.
- **Khuyến nghị:** bỏ bit SUID và gỡ bản sao không cần thiết; định kỳ so danh sách SUID với baseline.

### FS-04 · Thư mục ai cũng ghi nhưng thiếu sticky bit — **Trung bình**
- **Bằng chứng** (`FS-04.txt`): `drwxrwxrwx 777 root:root /srv/share` (do seed) và **phát hiện phụ** `drwxrwxrwx 777 labadmin:labadmin /home/labadmin/.linuxmint`, `.../.linuxmint/mintupdate` (do Update Manager của Mint tạo khi đăng nhập giao diện, không có ở lần rà S0)
- **Rủi ro:** bất kỳ ai cũng tạo, sửa, xóa hoặc thay thế tệp của người khác trong thư mục; với thư mục cấu hình của ứng dụng có thể dẫn tới chèn dữ liệu độc.
- **Khuyến nghị:** /srv/share → `root:labshare` `3770` (setgid + sticky, chỉ nhóm được dùng); thư mục trong /home → `chmod o-w`.

### FS-06 · Tệp mồ côi — **Thấp**
- **Bằng chứng** (`FS-06.txt`): `-rw-r--r-- 644 UNKNOWN:UNKNOWN /srv/legacy-data/report.csv` (UID/GID 4242 không tồn tại)
- **Rủi ro:** nếu sau này tạo tài khoản mới nhận UID 4242, tài khoản đó tự động sở hữu dữ liệu cũ; khó truy trách nhiệm.
- **Khuyến nghị:** gán chủ sở hữu hợp lệ (`root:root`, `0640`) hoặc xóa nếu không dùng.

### FS-07 · Script cron chạy bằng root nhưng ai cũng sửa được — **Cao**
- **Bằng chứng** (`FS-07.txt`): `-rwxrwxrwx 777 root:root /usr/local/bin/lab-backup.sh`, được gọi từ `/etc/cron.d/lab-backup` với người chạy `root` mỗi 30 phút
- **Rủi ro:** người dùng thường chèn lệnh vào script → cron thực thi bằng root trong tối đa 30 phút.
- **Khuyến nghị:** `chown root:root`, `chmod 0750`.

FS-05 (đối chứng): `/tmp`, `/var/tmp` đều `1777` — ĐẠT, xác nhận lệnh kiểm không báo sai trên thư mục chuẩn.

---

## Nhóm UPD — cấu hình cập nhật (B3-05)

### UPD-01 · Nâng cấp tự động bị tắt — **Trung bình**
- **Bằng chứng** (`UPD-01.txt`): không có `/var/lib/linuxmint/mintupdate-automatic-upgrades-enabled`; `mintupdate-automation-upgrade.timer: disabled`
- **Rủi ro:** bản vá chỉ được cài khi có người chủ động bấm cập nhật → khoảng hở kéo dài.
- **Khuyến nghị:** `mintupdate-automation upgrade enable`. (Ghi chú: Mint mặc định tắt tính năng này — ở S0 mục này cũng KHÔNG ĐẠT.)

### UPD-02 · Kho bản vá bảo mật bị vô hiệu — **Cao**
- **Bằng chứng** (`UPD-02.txt`): `official-package-repositories.list:9:# LAB-SEED deb http://security.ubuntu.com/ubuntu/ noble-security …`
- **Rủi ro:** hệ thống không nhận được bản vá bảo mật từ Ubuntu dù có chạy cập nhật.
- **Khuyến nghị:** bỏ dấu `#` khôi phục dòng `noble-security`, chạy `apt-get update`.

### UPD-03 · Kho gói bỏ qua kiểm chữ ký — **Cao**
- **Bằng chứng** (`UPD-03.txt`): `lab-local.list:1:deb [trusted=yes] file:/srv/localrepo ./`
- **Rủi ro:** apt chấp nhận gói không ký từ kho này; ai đặt được gói vào kho sẽ cài được mã chạy bằng root khi cập nhật.
- **Khuyến nghị:** gỡ kho; chỉ dùng kho có khóa GPG (`signed-by=`).

### UPD-04 · Còn nhiều gói chưa cập nhật — **Cao** (trạng thái thật, không gieo)
- **Bằng chứng** (`UPD-04.txt`): `Số gói chờ cập nhật: 533` (vd coreutils, libc6, gcc-13 từ `noble-updates`)
- **Rủi ro:** các lỗ hổng đã có bản sửa vẫn tồn tại trên máy.
- **Khuyến nghị:** `apt-get full-upgrade` sau khi khắc phục UPD-02/03/05; khởi động lại nếu kernel mới.

### UPD-05 · Gói mật mã bị giữ phiên bản — **Cao**
- **Bằng chứng** (`UPD-05.txt`): `Gói bị hold: libssl3t64, openssl`
- **Rủi ro:** thư viện TLS dùng chung cho SSH, apt, ứng dụng web không bao giờ được vá.
- **Khuyến nghị:** `apt-mark unhold openssl libssl3t64`, sau đó cập nhật.

UPD-06 (`NEEDRESTART-KSTA: 1`, kernel 6.14.0-37) và UPD-07 (nâng cấp gần nhất 2026-12-04) — ĐẠT ở S1, theo dõi lại sau `full-upgrade` vì kernel mới sẽ cần reboot.
