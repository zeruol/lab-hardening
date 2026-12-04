#!/usr/bin/env bash
# harden-svc.sh — B3-06 (TV1): khắc phục SVC-01 → SVC-07. Chạy TRƯỚC harden-fs.sh (FS cần user labapp).
#   sudo scripts/harden-svc.sh
# Nhật ký: evidence/after/harden-svc.log (có mốc @@ để tính gián đoạn)
set -euo pipefail
source "$(dirname "$0")/lib-harden.sh"
need_lab
LOG="$AFTER/harden-svc.log"
echo "### harden-svc | host=$(hostname) | by=${SUDO_USER:-root}" | tee -a "$LOG"
mark START

# SVC-01: tài khoản dịch vụ riêng, không đăng nhập được
id labapp >/dev/null 2>&1 || x useradd --system --no-create-home --home-dir /nonexistent --shell /usr/sbin/nologin labapp

# SVC-03: script ExecStart và thư mục ứng dụng thuộc root, chỉ root ghi
x chown root:root /opt/labapp /opt/labapp/run.sh
x chmod 0755 /opt/labapp /opt/labapp/run.sh
x chown -R root:root /opt/labapp/www
x chmod -R u=rwX,go=rX /opt/labapp/www
# Thư mục log: chỉ labapp ghi
x chown -R labapp:labapp /var/log/labapp
x chmod 0750 /var/log/labapp

# SVC-01 + SVC-04: chạy bằng labapp, thêm các tùy chọn cô lập của systemd
cat > /etc/systemd/system/labapp.service <<'EOF'
[Unit]
Description=LAB sample web app (hardened)
After=network.target

[Service]
User=labapp
Group=labapp
EnvironmentFile=-/opt/labapp/config.env
ExecStart=/opt/labapp/run.sh
Restart=on-failure
UMask=0027
# Cô lập hệ thống tệp
ProtectSystem=strict
ReadWritePaths=/var/log/labapp
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
# Không leo thang đặc quyền, không capability
NoNewPrivileges=yes
CapabilityBoundingSet=
AmbientCapabilities=
RestrictSUIDSGID=yes
# Bảo vệ nhân và tiến trình khác
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectKernelLogs=yes
ProtectControlGroups=yes
ProtectClock=yes
ProtectHostname=yes
ProtectProc=invisible
ProcSubset=pid
# Giới hạn mạng và lời gọi hệ thống
RestrictAddressFamilies=AF_INET AF_INET6 AF_UNIX
RestrictNamespaces=yes
RestrictRealtime=yes
LockPersonality=yes
MemoryDenyWriteExecute=yes
SystemCallArchitectures=native
SystemCallFilter=@system-service
SystemCallFilter=~@privileged

[Install]
WantedBy=multi-user.target
EOF
# SVC-02: tệp unit chỉ root ghi
x chown root:root /etc/systemd/system/labapp.service
x chmod 0644 /etc/systemd/system/labapp.service
x systemd-analyze verify /etc/systemd/system/labapp.service || true
x systemctl daemon-reload
mark RESTART_LABAPP
x systemctl restart labapp
sleep 2
health || { echo "[!] labapp không phục vụ HTTP sau khi gia cố — xem: journalctl -u labapp -n 30" | tee -a "$LOG"; exit 1; }
mark LABAPP_UP
x systemd-analyze security labapp.service --no-pager | tail -1

# SVC-05: cấm root đăng nhập SSH
x rm -f /etc/ssh/sshd_config.d/00-lab-seed.conf
echo "PermitRootLogin no" > /etc/ssh/sshd_config.d/10-lab-hardening.conf
x chmod 0644 /etc/ssh/sshd_config.d/10-lab-hardening.conf
x sshd -t
x systemctl reload ssh || true          # reload không cắt các phiên SSH đang mở

# SVC-06: thu hồi quyền sudo systemctl của tester
x rm -f /etc/sudoers.d/90-lab-tester
x visudo -c

# SVC-07: tắt hẳn dịch vụ thừa vsftpd
x systemctl disable --now vsftpd
x systemctl mask vsftpd

for f in /etc/systemd/system/labapp.service /etc/ssh/sshd_config.d/10-lab-hardening.conf; do keep "$f"; done
mark END
health
echo "[+] Xong harden-svc. Ghi 1 dòng vào changelog.md." | tee -a "$LOG"
