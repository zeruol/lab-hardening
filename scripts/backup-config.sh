#!/usr/bin/env bash
# backup-config.sh — B3-09: sao lưu cấu hình gốc (trạng thái S1) TRƯỚC khi gia cố.
#   sudo scripts/backup-config.sh
# Kết quả: evidence/config/<đường_dẫn>.orig + evidence/config/perms_before.txt + SHA256SUMS_orig
# Không sao lưu NỘI DUNG /etc/shadow và config.env (chứa bí mật) — chỉ ghi quyền của chúng.
set -euo pipefail
source "$(dirname "$0")/lib-harden.sh"
need_lab

FILES=(
  /etc/systemd/system/labapp.service /opt/labapp/run.sh
  /etc/ssh/sshd_config.d/00-lab-seed.conf /etc/sudoers.d/90-lab-tester /etc/vsftpd.conf
  /etc/cron.d/lab-backup /usr/local/bin/lab-backup.sh
  /etc/apt/sources.list.d/official-package-repositories.list /etc/apt/sources.list.d/lab-local.list
)
PERMS=(
  "${FILES[@]}" /etc/shadow /opt/labapp/config.env /opt/labapp /opt/labapp/www /var/log/labapp
  /usr/local/bin/lab-find /srv/share /srv/legacy-data/report.csv /tmp /var/tmp
)

n=0
for f in "${FILES[@]}"; do
  if [[ -f $f ]]; then cp -a "$f" "$CFG/$(echo "${f#/}" | tr / _).orig"; n=$((n+1)); fi
done

{
  echo "### host=$(hostname) | date=$(date -Is) | by=${SUDO_USER:-root} | trạng thái trước gia cố"
  for p in "${PERMS[@]}"; do stat -c '%A %a %U:%G %n' "$p" 2>/dev/null || echo "(không có) $p"; done
  echo; echo "# sudo -l -U tester"; sudo -l -U tester 2>&1
  echo; echo "# sshd -T"; sshd -T 2>/dev/null | grep -iE '^(permitrootlogin|passwordauthentication)'
  echo; echo "# dịch vụ"; systemctl is-enabled labapp vsftpd 2>&1 | paste -sd' '
  echo; echo "# apt-mark showhold"; apt-mark showhold
} > "$CFG/perms_before.txt"

(cd "$CFG" && sha256sum ./*.orig perms_before.txt > SHA256SUMS_orig)
echo "[+] Đã sao lưu $n tệp cấu hình + perms_before.txt vào $CFG"
