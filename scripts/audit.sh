#!/usr/bin/env bash
# audit.sh — rà soát 21 mục (SVC/FS/UPD), CHỈ ĐỌC, lưu bằng chứng + SHA256SUMS.
#   sudo scripts/audit.sh baseline   # ở S0, TRƯỚC khi seed: lấy 4 danh sách chuẩn
#   sudo scripts/audit.sh before     # ở S1 (sau seed)
#   sudo scripts/audit.sh after      # ở S2 (sau harden)
# Mỗi mục -> evidence/<mode>/<MÃ>.txt ; tổng hợp -> evidence/<mode>/summary.csv
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
MODE="${1:-}"
BASE="$REPO/evidence/before"          # nơi giữ 4 danh sách chuẩn (*_baseline.txt)

[[ $EUID -eq 0 ]] || { echo "[!] Chạy bằng sudo"; exit 1; }
[[ -f /etc/lab-vm-marker ]] || { echo "[!] Không phải VM LAB (thiếu /etc/lab-vm-marker)"; exit 1; }
case "$MODE" in baseline|before|after) ;; *) echo "Dùng: $0 baseline|before|after"; exit 2;; esac

banner() { echo "### host=$(hostname) | date=$(date -Is) | user=$(whoami) | sudo_from=${SUDO_USER:-?} | mode=$MODE"; }

# ---------- Chế độ baseline: 4 danh sách chuẩn ở S0 ----------
if [[ $MODE == baseline ]]; then
  mkdir -p "$BASE"
  systemctl list-unit-files --type=service --state=enabled --no-legend | awk '{print $1}' | sort > "$BASE/svc_baseline.txt"
  find / -xdev -type f -perm -4000 2>/dev/null | sort                              > "$BASE/suid_baseline.txt"
  find / -xdev -type f -perm -0002 ! -path '/proc/*' 2>/dev/null | sort            > "$BASE/ww_baseline.txt"
  find / -xdev \( -nouser -o -nogroup \) 2>/dev/null | sort                        > "$BASE/nouser_baseline.txt"
  { banner; wc -l "$BASE"/*_baseline.txt; } | tee "$BASE/baseline_info.txt"
  (cd "$BASE" && sha256sum ./*_baseline.txt baseline_info.txt > SHA256SUMS_baseline)
  echo "[+] Xong baseline -> $BASE"
  exit 0
fi

# ---------- Chế độ before/after ----------
OUT="$REPO/evidence/$MODE"
mkdir -p "$OUT"
echo "ma,ket_qua,mo_ta" > "$OUT/summary.csv"
PASS=0; FAIL=0; TODO=0

# run <MÃ> <mô tả> <tên hàm kiểm>
# Hàm kiểm in bằng chứng ra stdout và trả về: 0 = ĐẠT, 1 = KHÔNG ĐẠT, 3 = chưa viết
run() {
  local id=$1 desc=$2 fn=$3 rc f="$OUT/$1.txt"
  { banner; echo "# $id — $desc"; echo; } > "$f"
  "$fn" >> "$f" 2>&1; rc=$?
  case $rc in
    0) res=PASS; PASS=$((PASS+1)) ;;
    3) res=TODO; TODO=$((TODO+1)) ;;
    *) res=FAIL; FAIL=$((FAIL+1)) ;;
  esac
  echo -e "\n=> KẾT QUẢ: $res" >> "$f"
  echo "$id,$res,\"$desc\"" >> "$OUT/summary.csv"
  printf '%-7s %-5s %s\n' "$id" "$res" "$desc"
}

# ---------- Hàm phụ ----------
mode_of()  { stat -L -c '%a' "$1"; }                    # quyền bát phân của tệp thật (theo symlink)
show()     { stat -L -c '%A %a %U:%G %n' "$@" 2>&1; }    # dòng bằng chứng quyền (theo symlink)
# no_bits <tệp> <mặt nạ bát phân> : ĐẠT nếu tệp KHÔNG có bit nào trong mặt nạ
no_bits()  { (( (8#$(mode_of "$1") & 8#$2) == 0 )); }
# new_vs_base <tên baseline> : in dòng có trong danh sách hiện tại mà không có trong baseline (stdin = hiện tại)
new_vs_base() { comm -13 "$BASE/$1" <(sort -u); }

# =====================================================================
# Nhóm SVC — quyền dịch vụ (TV1, B2-02)
# =====================================================================
UNIT=/etc/systemd/system/labapp.service
svc01() {
  [[ -f $UNIT ]] || { echo "Không có labapp.service (trạng thái S0)"; return 0; }
  local u pid pu
  u=$(systemctl show -p User --value labapp); pid=$(systemctl show -p MainPID --value labapp)
  pu=$(ps -o user= -p "$pid" 2>/dev/null | tr -d ' ')
  echo "User= trong unit: '${u:-<trống = root>}' | tiến trình PID $pid chạy bằng: ${pu:-?}"
  [[ -n $u && $u != root && ${pu:-root} != root ]]
}
svc02() {
  [[ -f $UNIT ]] || { echo "Không có labapp.service"; return 0; }
  show "$UNIT"
  [[ $(stat -L -c %U "$UNIT") == root ]] && no_bits "$UNIT" 022
}
svc03() {
  [[ -f $UNIT ]] || { echo "Không có labapp.service"; return 0; }
  local exe; exe=$(grep -oP '^ExecStart=-?\K\S+' "$UNIT" | head -1)
  echo "ExecStart: $exe"; show "$exe" "$(dirname "$exe")"
  [[ $(stat -L -c %U "$exe") == root ]] && no_bits "$exe" 022 && no_bits "$(dirname "$exe")" 022
}
svc04() {
  [[ -f $UNIT ]] || { echo "Không có labapp.service"; return 0; }
  systemd-analyze security labapp.service --no-pager 2>&1 | tail -15
  local e; e=$(systemd-analyze security labapp.service --no-pager 2>/dev/null | grep -oP 'exposure level for .*: \K[0-9.]+')
  echo "Mức phơi nhiễm: ${e:-?} (đạt khi < 7.0)"
  [[ -n $e ]] && awk -v e="$e" 'BEGIN{exit !(e < 7.0)}'
}
svc05() {
  local v; v=$(sshd -T 2>/dev/null | awk 'tolower($1)=="permitrootlogin"{print $2}')
  echo "sshd -T: permitrootlogin ${v:-?}"; ls -l /etc/ssh/sshd_config.d/ 2>&1
  [[ $v == no || $v == prohibit-password || $v == without-password ]]
}
# Quyền NOPASSWD Mint cấp sẵn cho mọi user (công cụ hệ thống của Mint) — không tính là lỗi
MINT_SUDO_OK='/usr/bin/mintdrivers-|/usr/bin/mint-refresh-cache|/usr/lib/linuxmint/'
svc06() {
  local o bad; o=$(sudo -l -U tester 2>&1); echo "$o"; echo
  bad=$(grep -E 'NOPASSWD|\(ALL( : ALL)?\) ALL' <<<"$o" | grep -vE "$MINT_SUDO_OK")
  echo "Quyền sudo vượt mức mặc định của Mint: ${bad:-<không>}"
  [[ -z $bad ]]
}
svc07() {
  local extra
  extra=$(systemctl list-unit-files --type=service --state=enabled --no-legend | awk '{print $1}' \
          | new_vs_base svc_baseline.txt | grep -vx 'labapp.service')
  echo "Dịch vụ bật thêm so với baseline (trừ labapp): ${extra:-<không>}"
  echo "Cổng đang nghe:"; ss -ltnH | awk '{print "  "$4}'
  [[ -z $extra ]]
}

# =====================================================================
# Nhóm FS — quyền tệp/thư mục (TV2, B2-04)
# =====================================================================
fs01() {
  show /etc/shadow
  [[ $(stat -L -c %U /etc/shadow) == root ]] && no_bits /etc/shadow 037
}
fs02() {
  local f=/opt/labapp/config.env
  [[ -f $f ]] || { echo "Không có $f (trạng thái S0)"; return 0; }
  show "$f"; no_bits "$f" 007
}
fs03() {
  local extra; extra=$(find / -xdev -type f -perm -4000 2>/dev/null | new_vs_base suid_baseline.txt)
  echo "Tệp SUID mới so với baseline: ${extra:-<không>}"; [[ -n $extra ]] && show $extra
  [[ -z $extra ]]
}
fs04() {
  # Bỏ qua thư mục tạm bên trong /tmp, /var/tmp, /dev/shm (chính các thư mục này đã có sticky bit — xem FS-05)
  local d; d=$(find / -xdev -type d -perm -0002 ! -perm -1000 \
               ! -path '/tmp/*' ! -path '/var/tmp/*' ! -path '/dev/shm/*' 2>/dev/null)
  echo "Thư mục ai cũng ghi nhưng thiếu sticky bit: ${d:-<không>}"; [[ -n $d ]] && show $d
  [[ -z $d ]]
}
fs05() {   # ĐỐI CHỨNG — không gieo, phải ĐẠT ở cả trước và sau
  show /tmp /var/tmp
  [[ $(mode_of /tmp) == 1777 && $(mode_of /var/tmp) == 1777 ]]
}
fs06() {
  local extra; extra=$(find / -xdev \( -nouser -o -nogroup \) 2>/dev/null | new_vs_base nouser_baseline.txt)
  echo "Tệp mồ côi mới so với baseline: ${extra:-<không>}"; [[ -n $extra ]] && show $extra
  [[ -z $extra ]]
}
fs07() {
  local bad=0 f
  for f in $(grep -hvE '^\s*(#|$)' /etc/crontab /etc/cron.d/* 2>/dev/null | grep -oE '/[^ ;|&<>]+' | sort -u); do
    [[ -f $f && ! $f =~ ^/(dev|proc)/ ]] || continue
    show "$f"
    if [[ $(stat -L -c %U "$f") != root ]] || ! no_bits "$f" 022; then bad=1; fi
  done
  return $bad
}

# =====================================================================
# Nhóm UPD — cấu hình cập nhật (TV3, B2-06)
# =====================================================================
SRC=(/etc/apt/sources.list /etc/apt/sources.list.d/*.list)
upd01() {
  # 'mintupdate-automation upgrade enable' tạo tệp cờ này + bật timer (đã xác nhận trên Mint 22.3)
  local flag=/var/lib/linuxmint/mintupdate-automatic-upgrades-enabled t
  t=$(systemctl is-enabled mintupdate-automation-upgrade.timer 2>/dev/null)
  if [[ -e $flag ]]; then echo "Có tệp cờ: $flag"; else echo "Không có tệp cờ: $flag"; fi
  echo "mintupdate-automation-upgrade.timer: ${t:-?}"
  [[ -e $flag ]]
}
upd02() {
  grep -HnE 'noble-security' "${SRC[@]}" 2>/dev/null
  grep -hqE '^\s*deb\s.*noble-security' "${SRC[@]}" 2>/dev/null
}
upd03() {
  local t; t=$(grep -HnE 'trusted=yes' "${SRC[@]}" 2>/dev/null)
  echo "Kho bỏ kiểm chữ ký: ${t:-<không>}"; [[ -z $t ]]
}
upd04() {
  apt-get update -qq >/dev/null 2>&1 || echo "(apt-get update lỗi — dùng danh sách gói hiện có)"
  local n; n=$(apt-get -s -o Debug::NoLocking=1 dist-upgrade 2>/dev/null | grep -c '^Inst ')
  echo "Số gói chờ cập nhật: $n"; apt-get -s dist-upgrade 2>/dev/null | grep '^Inst ' | head -20
  [[ $n -eq 0 ]]
}
upd05() {
  local h; h=$(apt-mark showhold); echo "Gói bị hold: ${h:-<không>}"; [[ -z $h ]]
}
upd06() {
  local o k; o=$(needrestart -b 2>/dev/null); echo "$o"
  k=$(awk -F': ' '/NEEDRESTART-KSTA/{print $2}' <<<"$o")
  [[ $k == 1 ]]
}
upd07() {
  local last d
  last=$(zcat -f /var/log/apt/history.log* 2>/dev/null \
         | awk '/^Start-Date:/{d=$2} /^Upgrade:/{print d}' | sort | tail -1)
  if [[ -z $last ]]; then echo "Chưa có lần nâng cấp gói nào trong /var/log/apt/history.log*"; return 1; fi
  d=$(( ( $(date +%s) - $(date -d "$last" +%s) ) / 86400 ))
  echo "Lần nâng cấp gần nhất: $last ($d ngày trước; đạt khi ≤ 7)"; [[ $d -le 7 ]]
}

# ---------- Danh sách mục (sửa mô tả khi viết hàm) ----------
run SVC-01 "Dịch vụ labapp chạy bằng tài khoản không phải root"      svc01
run SVC-02 "Tệp unit labapp.service chỉ root ghi được"               svc02
run SVC-03 "Script ExecStart của labapp chỉ root ghi được"           svc03
run SVC-04 "labapp có tùy chọn cô lập systemd (exposure < 7)"        svc04
run SVC-05 "SSH không cho root đăng nhập"                            svc05
run SVC-06 "Tài khoản thường không được sudo systemctl"              svc06
run SVC-07 "Không có dịch vụ bật thêm ngoài baseline"                svc07
run FS-01  "/etc/shadow quyền 640 root:shadow"                       fs01
run FS-02  "Tệp bí mật của labapp không cho others đọc"              fs02
run FS-03  "Không có tệp SUID ngoài baseline"                        fs03
run FS-04  "Không có thư mục ai cũng ghi mà thiếu sticky bit"        fs04
run FS-05  "Đối chứng: /tmp, /var/tmp là 1777"                       fs05
run FS-06  "Không có tệp mồ côi (nouser/nogroup) ngoài baseline"     fs06
run FS-07  "Script do cron root chạy chỉ root ghi được"              fs07
run UPD-01 "Cập nhật tự động của Mint được bật"                      upd01
run UPD-02 "Kho noble-security đang bật"                             upd02
run UPD-03 "Không có kho [trusted=yes] bỏ kiểm chữ ký"               upd03
run UPD-04 "Không còn gói chờ cập nhật"                              upd04
run UPD-05 "Không có gói bị hold"                                    upd05
run UPD-06 "Kernel đang chạy là bản mới nhất (needrestart KSTA=1)"   upd06
run UPD-07 "Lần cập nhật gần nhất trong 7 ngày"                      upd07

echo "---"
echo "ĐẠT=$PASS  KHÔNG ĐẠT=$FAIL  CHƯA VIẾT=$TODO  (tổng 21)" | tee "$OUT/total.txt"
(cd "$OUT" && sha256sum ./*.txt summary.csv > SHA256SUMS)
echo "[+] Bằng chứng: $OUT  (kiểm: cd $OUT && sha256sum -c SHA256SUMS)"
