#!/usr/bin/env bash
# harden-fs.sh — B3-07 (TV2): khắc phục FS-01,02,03,04,06,07 (FS-05 là đối chứng, không đụng).
# Chạy SAU harden-svc.sh (FS-02 cần nhóm labapp).
#   sudo scripts/harden-fs.sh
set -euo pipefail
source "$(dirname "$0")/lib-harden.sh"
need_lab
LOG="$AFTER/harden-fs.log"
echo "### harden-fs | host=$(hostname) | by=${SUDO_USER:-root}" | tee -a "$LOG"
getent group labapp >/dev/null || { echo "[!] Chưa có nhóm labapp — chạy harden-svc.sh trước" | tee -a "$LOG"; exit 1; }
mark START

# FS-01: /etc/shadow về mặc định Ubuntu/Mint
x chown root:shadow /etc/shadow
x chmod 0640 /etc/shadow

# FS-02: tệp bí mật chỉ root ghi, nhóm labapp đọc, others không có quyền
x chown root:labapp /opt/labapp/config.env
x chmod 0640 /opt/labapp/config.env

# FS-03: gỡ tệp SUID ngoài danh sách chuẩn (bỏ bit trước, rồi xóa bản sao)
if [[ -e /usr/local/bin/lab-find ]]; then
  x chmod u-s /usr/local/bin/lab-find
  x rm -f /usr/local/bin/lab-find
fi

# FS-04: thư mục chia sẻ chỉ cho nhóm labshare; setgid giữ nhóm, sticky bit chống xóa tệp của người khác
x groupadd -f labshare
x chown root:labshare /srv/share
x chmod 3770 /srv/share
# FS-04 (phát hiện phụ, không do seed): Update Manager của Mint tạo ~/.linuxmint, ~/.linuxmint/mintupdate quyền 777
# → bỏ quyền ghi của others trên mọi thư mục ai cũng ghi mà thiếu sticky bit trong /home
while IFS= read -r d; do x chmod o-w "$d"; done < <(find /home -xdev -type d -perm -0002 ! -perm -1000 2>/dev/null)

# FS-06: gán chủ sở hữu hợp lệ cho tệp mồ côi
x chown root:root /srv/legacy-data/report.csv
x chmod 0640 /srv/legacy-data/report.csv

# FS-07: script do cron root chạy chỉ root sửa được
x chown root:root /usr/local/bin/lab-backup.sh
x chmod 0750 /usr/local/bin/lab-backup.sh

for f in /etc/shadow /opt/labapp/config.env /srv/share /srv/legacy-data/report.csv /usr/local/bin/lab-backup.sh; do
  stat -c '%A %a %U:%G %n' "$f" | tee -a "$LOG"
done
stat -c '%A %a %U:%G %n' /etc/shadow /opt/labapp/config.env /srv/share /srv/legacy-data/report.csv \
  /usr/local/bin/lab-backup.sh > "$CFG/perms_after_fs.txt"
mark END
health || true
echo "[+] Xong harden-fs. Ghi 1 dòng vào changelog.md." | tee -a "$LOG"
