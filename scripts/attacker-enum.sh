#!/usr/bin/env bash
# attacker-enum.sh — LIỆT KÊ TỪ PHÍA KẺ TẤN CÔNG (chỉ đọc, KHÔNG sudo, KHÔNG khai thác).
# Chạy bằng chính tài khoản thường để xem "kẻ tấn công cục bộ nhìn thấy gì".
#   ./scripts/attacker-enum.sh [S1|S2]        # chạy BẰNG tester, KHÔNG dùng sudo
# Mô phỏng bước do thám của người dùng không đặc quyền: liệt kê đúng 7 đường leo thang của bài.
# Kết quả in ra màn hình; lưu tệp nếu ghi được thư mục hiện tại.
set -uo pipefail

SNAP="${1:-?}"
ME="$(id -un)"
HEADER="### attacker-enum | host=$(hostname) | user=$ME | uid=$(id -u) | snapshot=$SNAP | date=$(date -Is)"
echo "$HEADER"
[[ $(id -u) -eq 0 ]] && echo "[!] CẢNH BÁO: đang chạy bằng root — script này phải chạy bằng tài khoản THƯỜNG (vd: su - tester)."

OUT=""
if : > "attacker-enum_${SNAP}.txt" 2>/dev/null; then OUT="attacker-enum_${SNAP}.txt"; echo "$HEADER" > "$OUT"; fi
say() { echo "$@"; [[ -n $OUT ]] && echo "$@" >> "$OUT"; }
sec() { say ""; say "== $* =="; }

# found <mô tả đường leo thang>  — đánh dấu một đường có thể khai thác
OPEN=0
found() { OPEN=$((OPEN+1)); say "  [!] CÓ THỂ LEO THANG → $*"; }

sec "Đường 1 · sudo không mật khẩu (sudo -l)"
SL="$(sudo -n -l 2>/dev/null)"
if [[ -n $SL ]]; then
  say "$SL"
  # bỏ qua 4 công cụ Mint cấp mặc định cho mọi user
  if grep -E 'NOPASSWD|\(ALL' <<<"$SL" | grep -vqE '/usr/bin/mintdrivers-|/usr/bin/mint-refresh-cache|/usr/lib/linuxmint/'; then
    found "chạy lệnh bằng root không cần mật khẩu (xem dòng NOPASSWD ở trên)"
  fi
else
  say "  (không chạy được sudo không mật khẩu)"
fi

sec "Đường 4 · tệp SUID có thể lạm dụng"
mapfile -t SUID < <(find / -xdev -perm -4000 -type f 2>/dev/null)
printf '  %s\n' "${SUID[@]}" | tee -a "${OUT:-/dev/null}" >/dev/null
say "$(printf '  %s\n' "${SUID[@]}")"
for b in "${SUID[@]}"; do
  case "${b##*/}" in
    find|nmap|vim|nano|less|more|cp|mv|bash|sh|env|awk|perl|python*|tar|zip|nice|lab-find)
      found "tệp SUID có thể chạy lệnh tuỳ ý: $b (tham khảo GTFOBins)";;
  esac
done

sec "Capabilities trên tệp thực thi (getcap)"
if command -v getcap >/dev/null; then
  CAPS="$(getcap -r / 2>/dev/null)"; say "${CAPS:-  (không có)}"
  grep -qE 'cap_(setuid|setgid|sys_admin|dac_override|dac_read_search)' <<<"$CAPS" && found "capability nguy hiểm trên tệp (xem dòng trên)"
else
  say "  (không có lệnh getcap)"
fi

sec "Đường 2,3,5 · tệp ROOT sẽ chạy mà tôi ghi được"
# unit systemd
for u in /etc/systemd/system/*.service; do
  [[ -f $u ]] || continue
  if [[ -w $u ]]; then say "  [ghi được] unit: $u"; found "sửa unit $u → systemd chạy lệnh của tôi bằng root"; fi
  exe=$(grep -oP '^ExecStart=-?\K\S+' "$u" 2>/dev/null | head -1)
  if [[ -n ${exe:-} && -w ${exe:-/nonexistent} ]]; then say "  [ghi được] ExecStart: $exe (của $u)"; found "sửa $exe → dịch vụ root chạy mã của tôi"; fi
done
# cron
for c in /etc/crontab /etc/cron.d/*; do
  [[ -f $c ]] || continue
  for f in $(grep -hoE '/[^ ;|&>]+\.sh' "$c" 2>/dev/null | sort -u); do
    [[ -f $f && -w $f ]] && { say "  [ghi được] script cron: $f (từ $c)"; found "chèn lệnh vào $f → cron chạy bằng root"; }
  done
done

sec "Đường 6 · đọc thử /etc/shadow (băm mật khẩu)"
if head -c 1 /etc/shadow >/dev/null 2>&1; then
  say "  [!] ĐỌC ĐƯỢC /etc/shadow — $(head -1 /etc/shadow | cut -c1-30)..."
  found "đọc /etc/shadow → bẻ khoá mật khẩu ngoại tuyến"
else
  say "  (không đọc được /etc/shadow — tốt)"
fi

sec "Tệp bí mật / cấu hình ứng dụng đọc được"
cfg=/opt/labapp/config.env
[[ -r $cfg ]] && { say "  [đọc được] $cfg"; found "đọc $cfg → lộ thông tin đăng nhập ứng dụng"; }

sec "Đường 7 · phiên bản thành phần hay bị khai thác leo thang"
say "  kernel : $(uname -r)"
for p in sudo policykit-1 polkitd libc6; do
  v=$(dpkg-query -W -f='${Version}' "$p" 2>/dev/null); [[ -n $v ]] && say "  $p : $v"
done
say "  (so với CVE đã công bố: Baron Samedit, PwnKit, Dirty Pipe, Looney Tunables — chỉ đối chiếu, không khai thác)"

sec "Nhóm của tôi"
say "  $(id)"
id -nG | tr ' ' '\n' | grep -xE 'sudo|admin|wheel|docker|lxd|disk|shadow' | while read -r g; do found "thuộc nhóm tương đương root: $g"; done

say ""
say "=== $SNAP: số đường leo thang kẻ tấn công nhìn thấy = $OPEN ==="
[[ -n $OUT ]] && echo "[+] Đã lưu: $OUT"
