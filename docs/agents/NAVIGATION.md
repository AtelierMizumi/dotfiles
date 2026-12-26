# Điều hướng repo dotfiles cho agent

Mục tiêu: tìm đúng file trong ít lệnh nhất, tốn ít token. Đọc file này trước khi `find`/`rg` lung tung.

## 1. Bản đồ thư mục

Mỗi thư mục cấp đầu (trừ `docs/`, `scripts/`, `tests/`, `system/`) là một **stow package**: nội dung bên trong mirror
đúng cây `$HOME`. Ví dụ `niri/.config/niri/config.kdl` → `~/.config/niri/config.kdl`.

| Thư mục | Nội dung | Mirror tới |
|---|---|---|
| `niri/` | compositor config, scripts (`.config/niri/scripts/`), portal | `~/.config/niri`, `~/.config/xdg-desktop-portal` |
| `noctalia/` | shell config, palette `Mizu.json`, template `niri-colors.kdl` | `~/.config/noctalia` |
| `quickshell/` | shell mizu (QML + JS), `mizu/modules`, `mizu/services` | `~/.config/quickshell` |
| `pipewire/` | filter-chain, wireplumber; `clean-voice-pvad/` là C LADSPA plugin (Makefile + `.so` có sẵn) | `~/.config/pipewire`, `~/.config/wireplumber` |
| `libinput/` | plugin Lua (`00-niri-probe.lua`) | `~/.config/libinput` |
| `systemd/` | user units (`mizu-l2d-wall`, `pipewire-clean-voice-mic`) | `~/.config/systemd/user` |
| `system/etc/` | file hệ thống (`/etc`) — **chỉ user chạy `sudo`**, xem `CLAUDE.md` | `/etc` |
| `scripts/` | script cài đặt/kiểm tra; `scripts/dev/` là công cụ dev (nested niri, orphan check, palette sheet) | không stow |
| `tests/` | `run-all.sh`, `test_*.sh`, `test_*.py`, `js/`, `stubs/` | không stow |
| `docs/` | `USAGE.md` (người dùng), `PERFORMANCE.md`, `KERNEL-TUNING.md`, `adr/`, `research/`, `superpowers/` (plan/spec), `baseline/`, `screenshots/`, `videos/` | không stow |

Ở cấp gốc: `README.md` (trang chọn desktop), `SPECIFICATION.md` (spec chi tiết), `CHANGELOG.md`,
`AGENTS.md` / `CLAUDE.md` / `GEMINI.md` (cùng nội dung, chỉ quy tắc ngắn).

## 2. Tìm file: lệnh nhanh

```bash
# Tên file theo mẫu (bỏ qua .git và __pycache__)
rg --files -g '*mizu*' | rg -v __pycache__

# Nội dung, chỉ liệt kê tên file (tiết kiệm token hơn in dòng)
rg -l 'từ_khóa' niri quickshell scripts tests

# Tìm kèm số dòng, giới hạn đầu ra
rg -n 'từ_khóa' scripts | head -40

# Đọc một đoạn thay vì cả file
sed -n '120,180p' path/to/file
```

Quy tắc:
- Luôn dùng `rg`, không `grep -r` (chậm và in cả `.git`).
- Không đọc cả `docs/superpowers/`, `docs/research/` khi chỉ cần một con số: dùng `rg -n` rồi đọc đúng đoạn.
- `docs/research/sekaipop-harvest-map.md` và `docs/research/mizu-l2d-tech-design.md` rất dài: luôn đọc theo `offset/limit`.
- `libinput/.../*.so`, `*.so`, `*.png`, `*.mp4` là binary: không `Read`/`cat`.

## 3. Tìm theo việc (task → file)

| Việc | Bắt đầu ở đâu |
|---|---|
| Đổi phím tắt niri | `niri/.config/niri/config.kdl` (`binds {}`) |
| Đổi layout/cửa sổ tự động | `niri/.config/niri/scripts/niri-layout-rules`, `niri-layout-save/restore` |
| Đổi màu theo wallpaper | `noctalia/.config/noctalia/` + `niri/.config/niri/scripts/sync-theme` |
| Shell mizu (UI) | `quickshell/.config/quickshell/mizu/` (`modules/`, `services/`, `modules/common/functions/*.js`) |
| Chuyển shell Mizu ↔ Noctalia | `scripts/switch-shell.sh`, `niri/.config/niri/scripts/shell-start`, `shell-ipc` |
| Mic khử tiếng ồn | `pipewire/.config/pipewire/filter-chain.conf.d/20-clean-voice-mic.conf`, `pipewire/clean-voice-pvad/`, `scripts/clean-voice-enroll.py`, `docs/research/clean-voice-mic-*.md` |
| Tai nghe/DAC (EQ, volume) | `pipewire/.config/pipewire/filter-chain.conf.d/30-*`, `wireplumber.conf.d/5[56]-*` |
| Wallpaper Live2D | `niri/.config/niri/scripts/mizu-l2d`, `systemd/.config/systemd/user/mizu-l2d-wall.service`, `docs/research/mizu-l2d-*.md` |
| Firewall | `scripts/setup-firewall.sh` (test: `tests/test_setup_firewall.sh`) |
| Kernel/tuning | `scripts/apply-kernel-tuning.sh`, `docs/KERNEL-TUNING.md` |
| Kiểm tra Plasma không bị hỏng | `scripts/check-plasma-intact.sh` |
| Cài đặt từ TTY | `docs/rices/mizu-v3/README.md` mục "Install runbook" (phase + gate), `SPECIFICATION.md` §10 |
| Hiệu năng | `docs/PERFORMANCE.md`, `scripts/dev/measure-idle.sh` |
| Quyết định kiến trúc | `docs/adr/` |

## 4. Kiểm thử

```bash
bash tests/run-all.sh                 # toàn bộ: shellcheck + test_*.sh + test_*.py
bash tests/test_niri_config.sh        # một file cụ thể
python3 -I -B tests/test_mizu_l2d.py  # file Python (repo chạy python3 với -I -B, xem tests/run-all.sh)
```

`tests/stubs/` chứa stub của lệnh hệ thống (ví dụ `pacman`) để test không chạm máy thật.

## 5. Quy tắc làm việc (rút gọn từ CLAUDE.md/AGENTS.md)

- Không `stow` từ worktree dưới `.claude/worktrees/`; stow từ checkout chính.
- Không đụng file Plasma: `kdeglobals`, `mimeapps.list`, `gtk-*`, `xdg-desktop-portal/*`.
- Không đọc/sửa palette template Noctalia ngoài `niri-colors.kdl`.
- Lệnh cần `sudo`: đưa cho user chạy, không tự chạy.
- Không commit `__pycache__`, file `.so` tự build, hay ảnh/video lớn không cần thiết.

## 6. Tiết kiệm token

1. Đọc file này + `rg -l` trước; đừng `ls -R` cả repo.
2. Dùng `rg -n -m 5` để lấy vị trí, rồi `Read` với `offset`/`limit`.
3. Trước khi sửa, kiểm tra `git status --short` một lần; trạng thái thay đổi rất nhanh trong repo này.
4. Với câu hỏi "cái này ở đâu", trả lời bằng đường dẫn `file:line`, không dán nội dung file.
