#!/usr/bin/env bash
# lpe-check.sh — đánh giá các đường LEO THANG ĐẶC QUYỀN CỤC BỘ phổ biến (chỉ đọc, không khai thác).
# Bổ sung cho audit.sh (21 mục): 6 kiểm tra theo mô hình kẻ tấn công = tài khoản thường "tester".
#   sudo scripts/lpe-check.sh S1|S2
# Kết quả -> evidence/after/lpe_<S1|S2>.txt (+ .sha256)
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
SNAP="${1:-}"
U=tester
[[ $EUID -eq 0 ]] || { echo "[!] Chạy bằng sudo"; exit 1; }
[[ -f /etc/lab-vm-marker ]] || { echo "[!] Không phải VM LAB"; exit 1; }
[[ $SNAP == S1 || $SNAP == S2 ]] || { echo "Dùng: $0 S1|S2"; exit 2; }

OUT="$REPO/evidence/after/lpe_$SNAP.txt"
mkdir -p "$(dirname "$OUT")"
echo "### host=$(hostname) | date=$(date -Is) | user=$(whoami) | sudo_from=${SUDO_USER:-?} | snapshot=$SNAP | kernel=$(uname -r)" > "$OUT"
PASS=0; FAIL=0

chk() {   # chk <MÃ> <mô tả> <hàm>  — hàm in bằng chứng, trả 0 = không có đường leo thang
  local id=$1 d=$2 fn=$3 o rc
  o=$("$fn" 2>&1); rc=$?
  if [[ $rc -eq 0 ]]; then PASS=$((PASS+1)); r=PASS; else FAIL=$((FAIL+1)); r=FAIL; fi
  printf '%-7s %-4s %s\n' "$id" "$r" "$d" | tee -a "$OUT"
  sed 's/^/        /' <<<"$o" >> "$OUT"
}

# LPE-01: tệp thực thi mang capability nguy hiểm (tương đương root khi chạy)
lpe01() {
  local all bad
  all=$(getcap -r / 2>/dev/null)
  echo "${all:-<không có tệp mang capability>}"
  bad=$(grep -E 'cap_(setuid|setgid|sys_admin|dac_override|dac_read_search|sys_ptrace|sys_module|chown|fowner)' <<<"$all")
  echo "Nguy hiểm: ${bad:-<không>}"; [[ -z $bad ]]
}

# LPE-02: thư mục trong PATH của root/sudo mà người khác ghi được (chèn lệnh giả)
lpe02() {
  local sp d bad=0
  sp=$(sudo -l -U root 2>/dev/null | grep -oP 'secure_path=\K[^,]+' | tr -d '\\' | head -1)
  sp=${sp:-/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin}
  echo "secure_path: $sp"
  IFS=: read -ra dirs <<<"$sp"
  for d in "${dirs[@]}"; do
    [[ -d $d ]] || continue
    stat -L -c '%A %a %U:%G %n' "$d"
    if [[ $(stat -L -c %U "$d") != root ]] || (( (8#$(stat -L -c %a "$d") & 8#022) != 0 )); then bad=1; fi
  done
  return $bad
}

# LPE-03: tài khoản thường thuộc nhóm có quyền tương đương root
lpe03() {
  local g bad
  g=$(id -nG "$U"); echo "Nhóm của $U: $g"
  bad=$(tr ' ' '\n' <<<"$g" | grep -xE 'sudo|admin|wheel|docker|lxd|disk|shadow|root' | paste -sd' ')
  echo "Nhóm nguy hiểm: ${bad:-<không>}"; [[ -z $bad ]]
}

# LPE-04: tệp danh tính / phân quyền ghi được bởi người không phải root
lpe04() {
  local f bad=0
  for f in /etc/passwd /etc/group /etc/shadow /etc/gshadow /etc/sudoers /etc/sudoers.d/* /etc/crontab /etc/cron.d/*; do
    [[ -e $f ]] || continue
    stat -c '%A %a %U:%G %n' "$f"
    if [[ $(stat -c %U "$f") != root ]] || (( (8#$(stat -c %a "$f") & 8#002) != 0 )); then bad=1; fi
    if sudo -n -u "$U" test -w "$f" 2>/dev/null; then echo "  -> $U GHI ĐƯỢC $f"; bad=1; fi
  done
  return $bad
}

# LPE-05: tệp SGID nằm ngoài thư mục hệ thống chuẩn
lpe05() {
  local x
  x=$(find / -xdev -type f -perm -2000 2>/dev/null | grep -vE '^/(usr/)?(s?bin|lib|libexec)/|^/usr/lib/' )
  echo "SGID ngoài thư mục hệ thống: ${x:-<không>}"; [[ -z $x ]]
}

# LPE-06: thành phần thường bị khai thác leo thang (kernel, sudo, polkit, glibc, openssl) còn bản vá chưa cài?
lpe06() {
  local p pend
  for p in sudo polkitd pkexec libc6 openssl libssl3t64; do
    dpkg-query -W -f='${Package} ${Version}\n' "$p" 2>/dev/null
  done
  echo "kernel đang chạy: $(uname -r)"
  pend=$(apt-get -s -o Debug::NoLocking=1 dist-upgrade 2>/dev/null \
         | grep -E '^Inst (sudo|polkitd|pkexec|libpolkit|libc6|openssl|libssl3t64|linux-image|linux-generic)' )
  echo "Bản vá còn chờ: ${pend:-<không>}"
  needrestart -b 2>/dev/null | grep -E 'KSTA|KCUR|KEXP'
  [[ -z $pend ]] && needrestart -b 2>/dev/null | grep -q 'NEEDRESTART-KSTA: 1'
}

chk LPE-01 "Không có capability nguy hiểm trên tệp thực thi"             lpe01
chk LPE-02 "Thư mục trong PATH của root chỉ root ghi"                      lpe02
chk LPE-03 "$U không thuộc nhóm tương đương root"                         lpe03
chk LPE-04 "Tệp danh tính/sudoers/cron chỉ root ghi"                       lpe04
chk LPE-05 "Không có SGID ngoài thư mục hệ thống"                          lpe05
chk LPE-06 "Kernel/sudo/polkit/glibc/openssl không còn bản vá chờ"         lpe06

echo "--- $SNAP: ĐẠT=$PASS KHÔNG ĐẠT=$FAIL (tổng 6)" | tee -a "$OUT"
sha256sum "$OUT" > "$OUT.sha256"
