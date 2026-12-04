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

# =====================================================================
# Nhóm SVC — quyền dịch vụ (TV1 điền ở B2-02)
# =====================================================================
svc01() { return 3; }
svc02() { return 3; }
svc03() { return 3; }
svc04() { return 3; }
svc05() { return 3; }
svc06() { return 3; }
svc07() { return 3; }

# =====================================================================
# Nhóm FS — quyền tệp/thư mục (TV2 điền ở B2-04)
# =====================================================================
fs01() { return 3; }
fs02() { return 3; }
fs03() { return 3; }
fs04() { return 3; }
fs05() { return 3; }
fs06() { return 3; }
fs07() { return 3; }

# =====================================================================
# Nhóm UPD — cấu hình cập nhật (TV3 điền ở B2-06)
# =====================================================================
upd01() { return 3; }
upd02() { return 3; }
upd03() { return 3; }
upd04() { return 3; }
upd05() { return 3; }
upd06() { return 3; }
upd07() { return 3; }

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
