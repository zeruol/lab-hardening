#!/usr/bin/env bash
# lib-harden.sh — phần dùng chung cho harden-*.sh và backup-config.sh (được source, không chạy trực tiếp)
# shellcheck disable=SC2034
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
CFG="$REPO/evidence/config"
AFTER="$REPO/evidence/after"

need_lab() {
  [[ $EUID -eq 0 ]] || { echo "[!] Chạy bằng sudo"; exit 1; }
  [[ -f /etc/lab-vm-marker ]] || { echo "[!] Không phải VM LAB (thiếu /etc/lab-vm-marker)"; exit 1; }
  mkdir -p "$CFG" "$AFTER"
}

# x <lệnh...> — in lệnh, chạy, ghi cả lệnh và kết quả vào $LOG
x() { echo "+ $*" | tee -a "$LOG"; "$@" 2>&1 | tee -a "$LOG"; return "${PIPESTATUS[0]}"; }

# Mốc thời gian để tính gián đoạn dịch vụ (B4-04)
mark() { echo "@@ $1 $(date -Is) labapp=$(systemctl is-active labapp 2>/dev/null)" | tee -a "$LOG"; }

# keep <tệp> — lưu bản sau gia cố vào evidence/config/<tên>.hardened (B4-05)
keep() { if [[ -e $1 ]]; then cp -a "$1" "$CFG/$(echo "${1#/}" | tr / _).hardened"; fi; }

# health — labapp còn chạy và còn phục vụ HTTP
health() {
  local code; code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 3 http://127.0.0.1:8080/ || true)
  echo "health: labapp=$(systemctl is-active labapp) http=$code" | tee -a "$LOG"
  [[ $code == 200 ]]
}
