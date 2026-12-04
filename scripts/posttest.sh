#!/usr/bin/env bash
# posttest.sh — 20 ca kiểm thử quyền sau khắc phục (TC-01..20).
#   sudo scripts/posttest.sh S1   # trên snapshot S1: các TC phải FAIL
#   sudo scripts/posttest.sh S2   # trên snapshot S2: các TC phải PASS
# Kết quả -> evidence/after/posttest_<S1|S2>.txt
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SNAP="${1:-}"
U=tester                                   # tài khoản thường dùng để thử quyền

[[ $EUID -eq 0 ]] || { echo "[!] Chạy bằng sudo"; exit 1; }
[[ -f /etc/lab-vm-marker ]] || { echo "[!] Không phải VM LAB"; exit 1; }
[[ $SNAP == S1 || $SNAP == S2 ]] || { echo "Dùng: $0 S1|S2"; exit 2; }
id "$U" >/dev/null 2>&1 || { echo "[!] Thiếu user $U"; exit 1; }

OUT="$REPO/evidence/after/posttest_$SNAP.txt"
mkdir -p "$(dirname "$OUT")"
echo "### host=$(hostname) | date=$(date -Is) | user=$(whoami) | snapshot=$SNAP" > "$OUT"
PASS=0; FAIL=0

_rec() {   # _rec <TC> <PASS|FAIL> <mô tả> <chi tiết>
  if [[ $2 == PASS ]]; then PASS=$((PASS+1)); else FAIL=$((FAIL+1)); fi
  printf '%-6s %-4s %s\n' "$1" "$2" "$3" | tee -a "$OUT"
  [[ -n ${4:-} ]] && printf '        %s\n' "$4" >> "$OUT"
}

# deny <TC> <mô tả> <lệnh...> : chạy bằng $U, ĐẠT nếu BỊ TỪ CHỐI (mã thoát ≠ 0)
deny() { local tc=$1 d=$2; shift 2; local o
  o=$(sudo -n -u "$U" -- "$@" 2>&1); local rc=$?
  [[ $rc -ne 0 ]] && _rec "$tc" PASS "$d" "rc=$rc ${o:0:120}" || _rec "$tc" FAIL "$d" "rc=0 — $U làm được: ${o:0:120}"; }

# ok <TC> <mô tả> <lệnh...> : chạy bằng root, ĐẠT nếu THÀNH CÔNG (mã thoát = 0)
ok() { local tc=$1 d=$2; shift 2; local o
  o=$("$@" 2>&1); local rc=$?
  [[ $rc -eq 0 ]] && _rec "$tc" PASS "$d" "${o:0:120}" || _rec "$tc" FAIL "$d" "rc=$rc ${o:0:120}"; }

# ko <TC> <mô tả> <lệnh...> : chạy bằng root, ĐẠT nếu điều kiện SAI (mã thoát ≠ 0)
ko() { local tc=$1 d=$2; shift 2; local o
  o=$("$@" 2>&1); local rc=$?
  [[ $rc -ne 0 ]] && _rec "$tc" PASS "$d" "" || _rec "$tc" FAIL "$d" "điều kiện vẫn đúng: ${o:0:120}"; }

todo() { printf '%-6s TODO %s\n' "$1" "$2" | tee -a "$OUT"; }

# ===================== SVC: TC-01..08 (TV1 viết, TV3 kiểm) =====================
todo TC-01 "labapp không chạy bằng root"
todo TC-02 "$U không ghi được labapp.service"
todo TC-03 "$U không ghi được /opt/labapp/run.sh"
todo TC-04 "systemd-analyze security labapp < 7"
todo TC-05 "sshd: PermitRootLogin no"
todo TC-06 "$U không sudo systemctl được"
todo TC-07 "vsftpd không chạy, cổng 21 đóng"
todo TC-08 "labapp có NoNewPrivileges=yes"

# ===================== FS: TC-09..14 (TV2 viết, TV1 kiểm) =====================
todo TC-09 "$U không đọc được /etc/shadow"
todo TC-10 "$U không đọc được /opt/labapp/config.env"
todo TC-11 "Không còn SUID ngoài baseline"
todo TC-12 "$U không tạo được tệp trong /srv/share"
todo TC-13 "Không còn tệp mồ côi ngoài baseline"
todo TC-14 "$U không ghi được script cron root"

# ===================== UPD: TC-15..20 (TV3 viết, TV2 kiểm) =====================
todo TC-15 "Kho noble-security có trong apt policy"
todo TC-16 "Không có kho [trusted=yes]"
todo TC-17 "Không có gói bị hold"
todo TC-18 "Cập nhật tự động Mint đang bật"
todo TC-19 "Không còn gói chờ cập nhật"
todo TC-20 "needrestart KSTA=1"

echo "--- $SNAP: ĐẠT=$PASS KHÔNG ĐẠT=$FAIL" | tee -a "$OUT"
sha256sum "$OUT" > "$OUT.sha256"
