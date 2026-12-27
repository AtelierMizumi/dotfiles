# Các desktop Linux của Mizumi

Ba desktop cho Arch Linux và compositor cuộn ngang [niri](https://github.com/YaLTeR/niri). Mỗi bản một phong cách khác hẳn, nên bạn chọn một: bấm vào ảnh để mở trang riêng của bản đó, có giới thiệu và cách cài.

[English](README.md)

## Mizu v3

[![Mizu v3: đồng hồ, thời tiết và lịch trên hình nền, cùng điện thoại 3D giữ các điều khiển](docs/screenshots/v3-control.jpg)](docs/rices/mizu-v3/README.vi.md)

Giao diện kính lấy màu từ hình nền, với một chiếc OnePlus 13 dạng 3D làm trung tâm điều khiển. Nên bắt đầu từ bản này.

**[Mở Mizu v3 →](docs/rices/mizu-v3/README.vi.md)**

## P3R

[![Menu của Persona 3 Reload trên desktop](https://raw.githubusercontent.com/AtelierMizumi/p3r-linux-rice/main/docs/screenshots/2026-12-menu.jpg)](https://github.com/AtelierMizumi/p3r-linux-rice/blob/main/README.vi.md)

Menu của *Persona 3 Reload* thành một desktop dùng được thật, từ màn hình khởi động đến trình mở ứng dụng. Viết bằng Rust và Vulkan, nằm trong repo riêng. Bạn cần có bản game của mình: repo không kèm file nào của game.

**[Mở P3R →](https://github.com/AtelierMizumi/p3r-linux-rice/blob/main/README.vi.md)** · [Thử menu ngay trên trình duyệt](https://p3r-menu.minhthuan.dev/)

## Mizu Live2D

[![Bản Mizu trước: thanh trên gồm các viên màu, trên một hình nền minh hoạ](https://raw.githubusercontent.com/AtelierMizumi/dotfiles/feat/mizu-l2d/docs/screenshots/desktop.jpg)](https://github.com/AtelierMizumi/dotfiles/tree/feat/mizu-l2d#readme)

Bản Mizu trước v3: thanh trên gồm các viên màu, và tuỳ chọn hình nền là nhân vật Live2D phản ứng theo chuột.

**[Mở Mizu Live2D →](https://github.com/AtelierMizumi/dotfiles/tree/feat/mizu-l2d#readme)**

## Cài trên máy mới

```sh
git clone https://github.com/AtelierMizumi/dotfiles
cd dotfiles
./install.sh p3r --assets ~/p3r-assets.tar.gz    # desktop Persona 3 Reload
./install.sh mizu                                # hoặc Mizu v3
```

`install.sh` hỏi trước khi bắt đầu, chỉ dùng `sudo` ở chỗ bắt buộc và không đụng tới desktop bạn đang có; `--dry-run` in ra những gì sẽ làm. Máy cần có `git` trước (`sudo pacman -Syu git` hoặc `sudo dnf install git`).

- **P3R** chạy trên Arch và họ hàng, Fedora và openSUSE Tumbleweed. Asset lấy từ bản game của chính bạn: lưu lại trên máy đang chạy rice bằng `./install.sh p3r --export-assets ~/p3r-assets.tar.gz`, hoặc [tự dựng](https://github.com/AtelierMizumi/p3r-linux-rice/blob/main/docs/install-assets.md).
- **Mizu v3** chỉ biết tên gói của Arch và họ hàng. Script dừng lại nếu có file của bạn nằm đúng chỗ cần dùng; `--backup` chuyển các file đó sang nơi khác.

Cập nhật: `./install.sh p3r --update` hoặc `./install.sh mizu --update`.

## So sánh

| | Mizu v3 | P3R | Mizu Live2D |
|---|---|---|---|
| **Hợp với** | Dùng hằng ngày | Người thích *Persona 3 Reload* | Người thích có nhân vật trên hình nền |
| **Viết bằng** | Quickshell | Rust, Vulkan, Quickshell | Quickshell |
| **Cần thêm** | Không | Bản game của bạn | Model Live2D |
| **Nằm ở** | nhánh này | [p3r-linux-rice](https://github.com/AtelierMizumi/p3r-linux-rice) | [`feat/mizu-l2d`](https://github.com/AtelierMizumi/dotfiles/tree/feat/mizu-l2d) |

Cả ba đều không đụng tới KDE Plasma: mỗi bản là một lựa chọn riêng ở màn hình đăng nhập.

> [!WARNING]
> Đây là cấu hình cá nhân, chỉnh cho đúng một chiếc laptop dùng card Intel và NVIDIA. Hãy đọc trước khi chạy.
