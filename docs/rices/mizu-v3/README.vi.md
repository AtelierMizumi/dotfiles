# Mizu v3

[← Tất cả desktop](../../../README.vi.md)

Desktop Arch Linux của mình: compositor cuộn ngang [niri](https://github.com/YaLTeR/niri), shell kính viết bằng [Quickshell](https://quickshell.outfoxxed.me), và một chiếc điện thoại 3D chứa các nút điều khiển. Cài song song với KDE Plasma mà không đổi gì của Plasma.

![Mizu v3: đồng hồ, thời tiết và lịch trên hình nền, cùng điện thoại 3D giữ các điều khiển](../../screenshots/v3-control.jpg)

[English](README.md) · [Hướng dẫn sử dụng](../../USAGE.md) · [Đặc tả](../../../SPECIFICATION.md)

- **Một chất kính chung** cho thanh trên, widget, bảng điều khiển và điện thoại; màu lấy từ hình nền.
- **Điện thoại làm trung tâm điều khiển:** OnePlus 13 dựng bằng Blender, giữ chuột phải để xoay.
- **Hiện cả điện thoại thật** bên trong chiếc điện thoại vẽ, qua scrcpy (hiện mới thử trên máy ảo).
- **Widget cho cả ngày:** đồng hồ, thời tiết, lịch (đọc Google Calendar), ghi chú, lời bài hát.
- **Hình nền Live2D** tuỳ chọn, qua [mizu-l2d](https://github.com/AtelierMizumi/mizu-l2d).
- **Gõ Anh, Việt, Nhật** chỉ với một phím chuyển.

## Xem thử trước khi cài

```sh
git clone https://github.com/AtelierMizumi/dotfiles
cd dotfiles
scripts/dev/nested-shell.sh start quickshell/.config/quickshell/mizu
scripts/dev/nested-shell.sh shot preview
scripts/dev/nested-shell.sh stop
```

Đây là cấu hình cá nhân, chỉnh cho đúng một chiếc laptop, nên hãy đọc trước khi chạy. Các bước cài thật nằm trong runbook của [README tiếng Anh](README.md#install).
