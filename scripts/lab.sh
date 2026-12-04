#!/usr/bin/env bash
# lab.sh — bộ điều phối: mỗi giai đoạn chỉ còn MỘT lệnh, đỡ phải dán nhiều dòng.
#   sudo scripts/lab.sh setup          # B1: cài gói + tạo tài khoản + tệp đánh dấu
#   sudo scripts/lab.sh baseline       # B1: 4 danh sách chuẩn + Lynis (chạy ở S0, trước khi seed)
#   sudo scripts/lab.sh seed           # B2/B3: gieo 17 lỗi
#   sudo scripts/lab.sh harden         # B4: gia cố SVC → FS → UPD (đúng thứ tự) + audit after
#   sudo scripts/lab.sh verify S1|S2   # B5: audit after + posttest + lpe-check cho một trạng thái
#   sudo scripts/lab.sh ops            # B5: kiểm tra vận hành (HTTP, journal, Lynis, sudo tester)
#        scripts/lab.sh attacker-deploy# B5: chép script kẻ tấn công ra /tmp cho tester (chạy bằng labadmin)
#        scripts/lab.sh help
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"; cd "$REPO" || exit 1
S="$REPO/scripts"
need_root(){ [[ $EUID -eq 0 ]] || { echo "[!] Lệnh này cần sudo: sudo scripts/lab.sh $1"; exit 1; }; }
line(){ echo; echo "========== $* =========="; }

case "${1:-help}" in
setup)
  need_root setup
  line "Cài gói"
  apt-get update
  apt-get install -y openssh-server lynis acl tree nginx needrestart git curl cron
  systemctl enable --now ssh nginx
  line "Tạo tài khoản"
  id tester >/dev/null 2>&1 || adduser --disabled-password --gecos "" tester
  for u in tv1 tv2 tv3; do id "$u" >/dev/null 2>&1 || adduser --disabled-password --gecos "" "$u"; usermod -aG sudo "$u"; done
  echo "[i] Đặt mật khẩu cho tester/tv1/tv2/tv3 bằng: sudo passwd <tên>"
  line "Tệp đánh dấu VM LAB"
  [[ -f /etc/lab-vm-marker ]] || echo "LAB-ONLY $(hostname) $(date -I)" > /etc/lab-vm-marker
  getent group sudo
  echo "[+] Xong setup. Tiếp theo: sudo scripts/lab.sh baseline (sau đó chụp snapshot S0)."
  ;;
baseline)
  need_root baseline
  line "4 danh sách chuẩn (audit baseline)"; "$S/audit.sh" baseline
  line "Lynis"; lynis audit system --quick >/dev/null 2>&1 || true
  grep hardening_index /var/log/lynis-report.dat | tee "$REPO/evidence/before/lynis_index.txt"
  echo "[+] Xong baseline. Chụp xong mốc thì mới seed."
  ;;
seed)
  need_root seed
  "$S/seed.sh" all
  echo "[+] Xong seed. Chụp snapshot S1, rồi: sudo scripts/lab.sh verify S1"
  ;;
harden)
  need_root harden
  line "harden-svc"; "$S/harden-svc.sh"
  line "harden-fs";  "$S/harden-fs.sh"
  line "harden-upd"; "$S/harden-upd.sh"
  line "audit after"; "$S/audit.sh" after | grep -E 'FAIL|ĐẠT=' || true
  echo "[+] Xong harden. Nếu harden-upd báo cần reboot: sudo reboot, rồi audit lại. Sau đó chụp S2."
  ;;
verify)
  need_root verify
  snap="${2:-}"; [[ $snap == S1 || $snap == S2 ]] || { echo "Dùng: sudo scripts/lab.sh verify S1|S2"; exit 2; }
  line "audit $snap"; "$S/audit.sh" "$( [[ $snap == S2 ]] && echo after || echo before )" | grep -E 'FAIL|ĐẠT=' || true
  line "posttest $snap"; "$S/posttest.sh" "$snap" | tail -3
  line "lpe-check $snap"; "$S/lpe-check.sh" "$snap" | tail -8
  echo "[+] Xong verify $snap."
  ;;
ops)
  need_root ops
  line "HTTP nginx (20 lần)"; for _ in $(seq 20); do curl -s -o /dev/null -w "%{http_code} %{time_total}\n" http://127.0.0.1; done | sort | uniq -c | head
  line "HTTP labapp (20 lần)"; for _ in $(seq 20); do curl -s -o /dev/null -w "%{http_code}\n" http://127.0.0.1:8080; done | sort | uniq -c
  line "Lỗi journal"; journalctl -p err -b --no-pager | tail -5
  line "sudo của tester"; sudo -l -U tester 2>&1 | grep -E 'NOPASSWD|ALL' || echo "(không có)"
  line "Lynis"; lynis audit system --quick >/dev/null 2>&1 || true; grep hardening_index /var/log/lynis-report.dat
  ;;
attacker-deploy)
  [[ -f "$S/attacker-enum.sh" ]] || { echo "[!] Chưa có attacker-enum.sh — git pull trước"; exit 1; }
  cp "$S/attacker-enum.sh" "$S/poc-lpe.sh" /tmp/ && chmod 755 /tmp/attacker-enum.sh /tmp/poc-lpe.sh
  echo "[+] Đã chép ra /tmp. Giờ SSH bằng tester rồi chạy: cd /tmp && ./attacker-enum.sh S1  (hoặc S2)"
  ;;
*)
  grep -E '^#( |   )' "$0" | sed 's/^# \{0,1\}//'
  ;;
esac
