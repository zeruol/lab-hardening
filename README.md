# lab-hardening

Bài LAB môn ATTT: **rà soát & gia cố sai cấu hình HĐH máy chủ** trên Linux Mint 22.3 Cinnamon (nền Ubuntu 24.04 "noble").
Ba nhóm sai cấu hình, 21 mục: **SVC** (quyền dịch vụ, TV1) · **FS** (quyền tệp/thư mục, TV2) · **UPD** (cấu hình cập nhật, TV3).
Không chạy mã khai thác; mọi thay đổi chỉ trên VM LAB có tệp `/etc/lab-vm-marker`.

## Môi trường

| Thành phần | Giá trị |
|---|---|
| VM | `LAB-Mint-Hardening` (VMware Workstation), 2 vCPU, 4 GB, 40 GB |
| Mạng | `ens33` Host-only 192.168.59.129 (SSH) · `ens37` NAT (ra Internet) |
| Tài khoản | `labadmin` (quản trị), `tv1` `tv2` `tv3` (sudo), `tester` (thường, để thử quyền) |
| Snapshot | `S0-CleanInstall` → `S1-Misconfigured` → `S2-Hardened` |

## Cấu trúc

```
scripts/     seed.sh, audit.sh, posttest.sh, harden-svc.sh, harden-fs.sh, harden-upd.sh
evidence/    before/  after/  config/   (tệp bằng chứng + SHA256SUMS)
report/      báo cáo, slide, ảnh chụp
changelog.md nhật ký mọi thay đổi trên VM chính
AGENTS.md    quy tắc cho Hermes Agent
```

## Quy trình

1. S0 → `sudo scripts/audit.sh baseline` (mốc chuẩn, **trước khi seed**)
2. `sudo scripts/seed.sh` → snapshot **S1** → `sudo scripts/audit.sh before`
3. `harden-svc.sh` → `harden-fs.sh` → `harden-upd.sh` (đúng thứ tự, đã duyệt PR) → snapshot **S2**
4. `sudo scripts/audit.sh after` · `sudo scripts/posttest.sh` trên S1 (phải FAIL) và S2 (phải PASS)

## Quy ước

- Mỗi lần sửa script = 1 commit, tiền tố tên người: `[TV2] FS: thêm kiểm FS-03`.
- Script `seed`/`harden` chỉ chạy trên VM chính sau khi người kiểm chéo duyệt PR.
- Mọi lệnh thay đổi hệ thống trên VM chính ghi 1 dòng vào `changelog.md`.
- Kiểm tính toàn vẹn bằng chứng: `cd evidence/before && sha256sum -c SHA256SUMS`.
