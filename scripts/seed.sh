#!/usr/bin/env bash
# seed.sh — gieo 17 sai cấu hình CỐ Ý lên VM LAB (chạy từ snapshot S0, SAU khi đã có baseline).
#   SVC-01..07 (7, TV1) · FS-01,02,03,04,06,07 (6, TV2; FS-05 là đối chứng) · UPD-01,02,03,05 (4, TV3)
#   UPD-04/06/07 giữ trạng thái thật của máy — không gieo.
# Không chứa mã khai thác. CHỈ chạy trên máy có /etc/lab-vm-marker.
#   sudo scripts/seed.sh [svc|fs|upd|all]      (mặc định: all — thứ tự svc → fs → upd)
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
PART="${1:-all}"
U=tester
LOG="$REPO/evidence/seed.log"

[[ $EUID -eq 0 ]] || { echo "[!] Chạy bằng sudo"; exit 1; }
[[ -f /etc/lab-vm-marker ]] || { echo "[!] Không phải VM LAB (thiếu /etc/lab-vm-marker)"; exit 1; }
[[ -f $REPO/evidence/before/suid_baseline.txt ]] || { echo "[!] Chưa có baseline — chạy 'audit.sh baseline' ở S0 trước"; exit 1; }
id "$U" >/dev/null 2>&1 || { echo "[!] Thiếu user $U"; exit 1; }
mkdir -p "$(dirname "$LOG")"

x() { echo "+ $*" | tee -a "$LOG"; "$@" 2>&1 | tee -a "$LOG"; return "${PIPESTATUS[0]}"; }
echo "### seed $PART | host=$(hostname) | date=$(date -Is) | by=${SUDO_USER:-root}" | tee -a "$LOG"

# ============================ SVC — quyền dịch vụ (TV1) ============================
seed_svc() {
  echo "== SVC ==" | tee -a "$LOG"
  # Ứng dụng mẫu labapp: web tĩnh python trên 127.0.0.1:8080, mỗi lần khởi động ghi 1 dòng log
  x mkdir -p /opt/labapp/www /var/log/labapp
  echo "labapp OK" > /opt/labapp/www/index.html
  cat > /opt/labapp/run.sh <<'EOF'
#!/bin/bash
echo "$(date -Is) labapp start uid=$(id -u)" >> /var/log/labapp/app.log
cd /opt/labapp/www
exec /usr/bin/python3 -m http.server 8080 --bind 127.0.0.1
EOF
  # SVC-03: script ExecStart thuộc tester và ai cũng ghi được
  x chown "$U:$U" /opt/labapp/run.sh
  x chmod 0777 /opt/labapp/run.sh
  # SVC-01: chạy bằng root · SVC-04: không có tùy chọn cô lập nào
  cat > /etc/systemd/system/labapp.service <<'EOF'
[Unit]
Description=LAB sample web app
After=network.target

[Service]
User=root
EnvironmentFile=-/opt/labapp/config.env
ExecStart=/opt/labapp/run.sh
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF
  # SVC-02: tệp unit ai cũng ghi được
  x chmod 0666 /etc/systemd/system/labapp.service
  x systemctl daemon-reload
  x systemctl enable --now labapp.service

  # SVC-05: cho root đăng nhập SSH (tệp 00- được đọc trước nên thắng)
  echo "PermitRootLogin yes" > /etc/ssh/sshd_config.d/00-lab-seed.conf
  x sshd -t
  x systemctl reload ssh || true

  # SVC-06: tester được sudo systemctl không cần mật khẩu (tương đương root)
  echo "$U ALL=(root) NOPASSWD: /usr/bin/systemctl" > /etc/sudoers.d/90-lab-tester
  x chmod 0440 /etc/sudoers.d/90-lab-tester
  x visudo -cf /etc/sudoers.d/90-lab-tester

  # SVC-07: dịch vụ thừa vsftpd, bật anonymous — không có trong svc_baseline
  DEBIAN_FRONTEND=noninteractive x apt-get install -y -qq vsftpd
  x sed -i -E 's/^#?anonymous_enable=.*/anonymous_enable=YES/' /etc/vsftpd.conf
  x systemctl enable vsftpd
  x systemctl restart vsftpd
}

# ============================ FS — quyền tệp/thư mục (TV2) ============================
seed_fs() {
  echo "== FS ==" | tee -a "$LOG"
  # FS-01: /etc/shadow ai cũng đọc được
  x chmod 0644 /etc/shadow
  # FS-02: tệp bí mật của labapp ai cũng đọc được
  x mkdir -p /opt/labapp
  printf 'DB_USER=labapp\nDB_PASSWORD=Lab-Only-Not-Real-2026\n' > /opt/labapp/config.env
  x chmod 0644 /opt/labapp/config.env
  # FS-03: bản sao find mang SUID (ngoài suid_baseline)
  x cp /usr/bin/find /usr/local/bin/lab-find
  x chmod 4755 /usr/local/bin/lab-find
  # FS-04: thư mục chia sẻ 777, thiếu sticky bit
  x mkdir -p /srv/share
  x chmod 0777 /srv/share
  # FS-05: ĐỐI CHỨNG — không gieo (/tmp, /var/tmp giữ 1777)
  # FS-06: tệp mồ côi (UID/GID 4242 không tồn tại) — để ngoài /var/log/labapp
  x mkdir -p /srv/legacy-data
  echo "id,report" > /srv/legacy-data/report.csv
  x chown 4242:4242 /srv/legacy-data/report.csv
  # FS-07: script do cron chạy bằng root nhưng ai cũng sửa được
  printf '#!/bin/bash\ntar -czf /var/backups/labapp-$(date +%%F).tgz /opt/labapp/www 2>/dev/null\n' > /usr/local/bin/lab-backup.sh
  x chmod 0777 /usr/local/bin/lab-backup.sh
  echo "*/30 * * * * root /usr/local/bin/lab-backup.sh" > /etc/cron.d/lab-backup
  x chmod 0644 /etc/cron.d/lab-backup
}

# ============================ UPD — cấu hình cập nhật (TV3) ============================
MINT_LIST=/etc/apt/sources.list.d/official-package-repositories.list
seed_upd() {
  echo "== UPD ==" | tee -a "$LOG"
  # UPD-01: tắt nâng cấp tự động của Mint (mặc định Mint đã tắt — đảm bảo trạng thái)
  if command -v mintupdate-automation >/dev/null; then x mintupdate-automation upgrade disable; fi
  # UPD-02: vô hiệu kho noble-security (lưu bản gốc để harden khôi phục)
  mkdir -p "$REPO/evidence/config"
  [[ -f $REPO/evidence/config/official-package-repositories.list.S0 ]] || cp -a "$MINT_LIST" "$REPO/evidence/config/official-package-repositories.list.S0"
  x sed -i -E 's|^(deb .*noble-security.*)|# LAB-SEED \1|' "$MINT_LIST"
  # UPD-03: kho cục bộ bỏ qua kiểm chữ ký
  x mkdir -p /srv/localrepo
  (cd /srv/localrepo && { apt-ftparchive packages . > Packages 2>/dev/null || : > Packages; })
  echo "deb [trusted=yes] file:/srv/localrepo ./" > /etc/apt/sources.list.d/lab-local.list
  # UPD-05: giữ (hold) gói OpenSSL — chặn bản vá
  x apt-mark hold openssl libssl3t64
  x apt-get update -qq || true
}

case "$PART" in
  svc) seed_svc ;;
  fs)  seed_fs ;;
  upd) seed_upd ;;
  all) seed_svc; seed_fs; seed_upd ;;
  *) echo "Tham số: svc|fs|upd|all"; exit 2 ;;
esac
echo "== Xong seed ($PART) ==" | tee -a "$LOG"
systemctl is-active labapp vsftpd 2>/dev/null | paste -sd' ' | sed 's/^/labapp vsftpd: /' || true
