#!/usr/bin/env bash
# harden-upd.sh — B3-08 (TV3): khắc phục UPD-01,02,03,05 rồi cập nhật hệ thống (UPD-04/06/07).
# Chạy SAU harden-svc.sh và harden-fs.sh.
#   sudo scripts/harden-upd.sh            # cập nhật, KHÔNG tự khởi động lại
#   sudo scripts/harden-upd.sh --reboot   # tự reboot nếu kernel mới (KSTA ≠ 1)
set -euo pipefail
source "$(dirname "$0")/lib-harden.sh"
need_lab
LOG="$AFTER/harden-upd.log"
MINT_LIST=/etc/apt/sources.list.d/official-package-repositories.list
REBOOT=0; [[ ${1:-} == --reboot ]] && REBOOT=1
echo "### harden-upd | host=$(hostname) | by=${SUDO_USER:-root}" | tee -a "$LOG"
mark START

# UPD-02: bật lại noble-security TRƯỚC khi cập nhật (để nhận bản vá bảo mật)
x sed -i -E 's|^# LAB-SEED (deb .*noble-security.*)|\1|' "$MINT_LIST"
x grep -nE '^deb .*noble-security' "$MINT_LIST"

# UPD-03: gỡ kho cục bộ bỏ kiểm chữ ký
x rm -f /etc/apt/sources.list.d/lab-local.list

# UPD-05: bỏ giữ gói OpenSSL
x apt-mark unhold openssl libssl3t64

# UPD-01: bật nâng cấp tự động của Mint
x mintupdate-automation upgrade enable || true

# UPD-04: cập nhật toàn bộ, giữ tệp cấu hình đang dùng, needrestart tự khởi động lại dịch vụ
export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
x apt-get update
mark UPGRADE_BEGIN
x apt-get -y -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold full-upgrade
mark UPGRADE_END
x apt-get -y autoremove

# UPD-06: kernel đang chạy có phải bản mới nhất?
KSTA=$(needrestart -b 2>/dev/null | awk -F': ' '/NEEDRESTART-KSTA/{print $2}')
echo "needrestart KSTA=$KSTA (1 = đang chạy kernel mới nhất)" | tee -a "$LOG"
keep "$MINT_LIST"
health || true
if [[ $KSTA != 1 ]]; then
  if (( REBOOT )); then mark REBOOT; echo "[*] Khởi động lại để nạp kernel mới..." | tee -a "$LOG"; sync; systemctl reboot
  else echo "[!] Cần reboot để nạp kernel mới: chạy 'sudo reboot', sau đó audit lại UPD-06." | tee -a "$LOG"; fi
fi
mark END
echo "[+] Xong harden-upd. Ghi 1 dòng vào changelog.md." | tee -a "$LOG"
