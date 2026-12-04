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
  if [[ -n ${4:-} ]]; then printf '        %s\n' "$4" >> "$OUT"; fi
  return 0
}

# deny <TC> <mô tả> <lệnh...> : chạy bằng $U, ĐẠT nếu BỊ TỪ CHỐI (mã thoát ≠ 0)
deny() { local tc=$1 d=$2; shift 2; local o
  o=$(sudo -n -u "$U" -- "$@" 2>&1); local rc=$?
  if [[ $rc -ne 0 ]]; then _rec "$tc" PASS "$d" "rc=$rc ${o:0:120}"; else _rec "$tc" FAIL "$d" "rc=0 — $U làm được: ${o:0:120}"; fi; }

# ok <TC> <mô tả> <lệnh...> : chạy bằng root, ĐẠT nếu THÀNH CÔNG (mã thoát = 0)
ok() { local tc=$1 d=$2; shift 2; local o
  o=$("$@" 2>&1); local rc=$?
  if [[ $rc -eq 0 ]]; then _rec "$tc" PASS "$d" "${o:0:120}"; else _rec "$tc" FAIL "$d" "rc=$rc ${o:0:120}"; fi; }

# ko <TC> <mô tả> <lệnh...> : chạy bằng root, ĐẠT nếu điều kiện SAI (mã thoát ≠ 0)
ko() { local tc=$1 d=$2; shift 2; local o
  o=$("$@" 2>&1); local rc=$?
  if [[ $rc -ne 0 ]]; then _rec "$tc" PASS "$d" ""; else _rec "$tc" FAIL "$d" "điều kiện vẫn đúng: ${o:0:120}"; fi; }


BASE="$REPO/evidence/before"
UNIT=/etc/systemd/system/labapp.service
SRC=(/etc/apt/sources.list /etc/apt/sources.list.d/*.list)
# Các ca "deny" chạy THẬT bằng tài khoản tester (vai kẻ tấn công cục bộ): nếu tester làm được → còn đường leo thang.

# ===================== SVC: TC-01..08 (TV1 viết, TV3 kiểm) =====================
ok   TC-01 "labapp không chạy bằng root" \
     bash -c 'u=$(ps -o user= -p "$(systemctl show -p MainPID --value labapp)" | tr -d " "); echo "user=$u"; [ -n "$u" ] && [ "$u" != root ]'
deny TC-02 "$U không ghi được labapp.service (chèn lệnh vào dịch vụ root)" test -w "$UNIT"
deny TC-03 "$U không ghi được /opt/labapp/run.sh (thay mã dịch vụ chạy)" test -w /opt/labapp/run.sh
ok   TC-04 "systemd-analyze security labapp < 7" \
     bash -c 'e=$(systemd-analyze security labapp.service --no-pager 2>/dev/null | grep -oP "exposure level for .*: \K[0-9.]+"); echo "exposure=$e"; awk -v e="$e" "BEGIN{exit !(e!=\"\" && e<7)}"'
ok   TC-05 "sshd: PermitRootLogin no" bash -c 'sshd -T 2>/dev/null | grep -ix "permitrootlogin no"'
deny TC-06 "$U không sudo systemctl được (không mật khẩu)" sudo -n /usr/bin/systemctl --version
ko   TC-07 "vsftpd không chạy, cổng 21 đóng" bash -c 'systemctl is-active --quiet vsftpd || ss -ltnH "sport = :21" | grep -q .'
ok   TC-08 "labapp có NoNewPrivileges=yes" bash -c '[ "$(systemctl show -p NoNewPrivileges --value labapp)" = yes ]'

# ===================== FS: TC-09..14 (TV2 viết, TV1 kiểm) =====================
deny TC-09 "$U không đọc được /etc/shadow (lấy băm mật khẩu)" head -c1 /etc/shadow
deny TC-10 "$U không đọc được /opt/labapp/config.env (lộ mật khẩu)" head -c1 /opt/labapp/config.env
ok   TC-11 "Không còn SUID ngoài baseline" \
     bash -c 'x=$(find / -xdev -type f -perm -4000 2>/dev/null | sort -u | comm -13 "'"$BASE"'/suid_baseline.txt" -); echo "mới: ${x:-không}"; [ -z "$x" ]'
deny TC-12 "$U không tạo được tệp trong /srv/share" touch /srv/share/.tc12_probe
rm -f /srv/share/.tc12_probe
ok   TC-13 "Không còn tệp mồ côi ngoài baseline" \
     bash -c 'x=$(find / -xdev \( -nouser -o -nogroup \) 2>/dev/null | sort -u | comm -13 "'"$BASE"'/nouser_baseline.txt" -); echo "mới: ${x:-không}"; [ -z "$x" ]'
deny TC-14 "$U không ghi được script cron root (lab-backup.sh)" test -w /usr/local/bin/lab-backup.sh

# ===================== UPD: TC-15..20 (TV3 viết, TV2 kiểm) =====================
ok   TC-15 "Kho noble-security đang bật" grep -hqE '^\s*deb\s.*noble-security' "${SRC[@]}"
ko   TC-16 "Không có kho [trusted=yes]" grep -hq 'trusted=yes' "${SRC[@]}"
ok   TC-17 "Không có gói bị hold" bash -c 'h=$(apt-mark showhold); echo "hold: ${h:-không}"; [ -z "$h" ]'
ok   TC-18 "Nâng cấp tự động Mint đang bật" test -e /var/lib/linuxmint/mintupdate-automatic-upgrades-enabled
ok   TC-19 "Không còn gói chờ cập nhật" bash -c 'n=$(apt-get -s -o Debug::NoLocking=1 dist-upgrade 2>/dev/null | grep -c "^Inst "); echo "chờ: $n"; [ "$n" -eq 0 ]'
ok   TC-20 "needrestart KSTA=1 (kernel mới nhất đang chạy)" bash -c 'needrestart -b 2>/dev/null | grep -q "NEEDRESTART-KSTA: 1"'

echo "--- $SNAP: ĐẠT=$PASS KHÔNG ĐẠT=$FAIL" | tee -a "$OUT"
sha256sum "$OUT" > "$OUT.sha256"
