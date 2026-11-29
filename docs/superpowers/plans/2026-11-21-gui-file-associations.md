# GUI File Associations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Nhấp đúp file dữ liệu mở đúng app GUI trong niri và KDE Plasma.

**Architecture:** Lập bảng kiểm kê theo MIME chuẩn từ cơ sở shared-mime-info và các desktop entry đã cài. Chỉ ghi các mặc định cần sửa vào override riêng từng phiên; kiểm chứng trên các file mẫu thật trong trình quản lý file.

**Tech Stack:** freedesktop MIME Applications, shared-mime-info, GIO, xdg-mime, KDE KService, Dolphin, Nautilus (Files).

**Spec:** [Phạm vi đã chốt](#phạm-vi-đã-chốt) trong tài liệu này (thay đổi cấu hình, không có subsystem mới).

## Global Constraints

- Chỉ sửa cấu hình cấp người dùng. Giữ nguyên `~/.config/mimeapps.list`, `~/.local/share/applications/mimeapps.list`, cấu hình Plasma khác và mọi file ở `/etc` hoặc `/usr`.
- Không đưa thiết lập KDE vào gói stow niri. Giữ symlink niri và sửa đúng file đích đang được dùng. Giữ `inode/directory=org.kde.dolphin.desktop` và mọi chỉnh sửa sẵn có không thuộc phạm vi.
- Không cài app mới; không thay hành vi của executable, installer, file lạ/generic `application/octet-stream`, hay URI scheme.
- Không sudo, commit hoặc push; không tự logout/đổi phiên của người dùng. Nếu chưa vào được Plasma, ghi rõ phần GUI Plasma còn chờ.

## Review Focus

- **ZIP thật vs. file mang đuôi `.zip`:** Task 1 ghi MIME phát hiện được cho ZIP hợp lệ và cho đúng file báo lỗi nếu còn truy cập được; nếu MIME khác, không suy luận từ đuôi.
- **Alias và MIME chuyên biệt:** Task 1 xác nhận `application/x-zip-compressed` là alias, giữ `application/zip` là key chính; không đổi định dạng chuyên biệt chỉ vì nội dung được đóng gói dạng ZIP.
- **Cùng desktop ID nhưng app không khả dụng:** Task 1 loại launcher thiếu `Exec`/`TryExec` khả dụng hoặc không hỗ trợ MIME sau chuẩn hóa; không chọn theo tên hiển thị.
- **Nhầm đối tượng:** Task 2 đối chiếu thư mục, executable, installer và `application/octet-stream` trước/sau; không bị đổi bởi override.
- **GIO đúng nhưng Dolphin sai:** Task 3 thử nhấp đúp thật trong từng phiên; nếu không khớp, chưa nghiệm thu dù query CLI đúng.

## Phạm vi đã chốt

- Rà toàn bộ MIME dữ liệu có nhận diện trên máy, kể cả đuôi hiếm; ưu tiên archive, ảnh, tài liệu và audio/video. Bảng báo cáo ít nhất có đuôi, MIME chuẩn, app mặc định của từng phiên, ứng viên GUI và quyết định. Không cần quét file cá nhân.
- Archive `.zip` → Ark (`org.kde.ark.desktop`), không phải Files/`osu!`; các archive thông thường khác ưu tiên Ark khi hỗ trợ. Ảnh thông thường `.png`, `.jpg`, `.webp` → Gwenview (`org.kde.gwenview.desktop`). Bảng tính `.xls`, `.xlsx` → LibreOffice Calc (`libreoffice-calc.desktop`). Giữ mục đã đúng.
- Audio/video mà mpv hỗ trợ → `mpv.desktop` ở cả hai phiên, gồm FLAC và Ogg audio. Với các format ngoài khả năng mpv, giữ mặc định GUI phù hợp; nếu sai và chỉ có một ứng viên GUI phù hợp thì chọn app đó. Nếu có nhiều ứng viên hợp lệ mà chưa có ưu tiên, báo để duyệt thay vì chọn đại. Nếu không có app GUI, giữ nguyên và ghi lại.
- Điểm xuất phát: query niri trả `osu!` cho ZIP, ảnh JPEG/WebP là Chrome; query theo KDE trả Ark và Gwenview cho các nhóm này. FLAC/Ogg audio trả Firefox trong cả hai. Files hiện trong ảnh báo lỗi không khớp với query ZIP, nên một kết quả CLI không đủ để nghiệm thu.

### Task 1: Kiểm kê và chốt diff trước khi viết

**Files:** Đọc `niri/.config/niri-mimeapps.list`, các file `*mimeapps.list` trong XDG config/data của phiên thực, `aliases`, `globs2`, và desktop entries trong các XDG data dir. Ghi `mime-audit.tsv` vào thư mục chạy riêng dưới `~/.hermes/cache/scratch/`.

**Interfaces:** Xuất TSV với header `extensions\tmime\tniri_before\tkde_before\tgui_candidates\tniri_target\tkde_target\treason`. Một dòng mỗi MIME chuẩn; ô target trống nghĩa là không sửa.

- [ ] Xác nhận `readlink -f ~/.config/niri-mimeapps.list` trỏ đúng file repo. Kiểm tra biến XDG thực tế của trình quản lý file; không dùng XDG của Bot Desktop. Khi chỉ mô phỏng precedence bằng `XDG_CURRENT_DESKTOP=KDE`, đánh dấu kết quả là mô phỏng, không phải phiên Plasma thật.
- [ ] Gộp glob/alias chuẩn; đọc desktop entry theo thứ tự ưu tiên XDG, gồm app Native/Flatpak nếu có. Lọc terminal app, `Hidden=true`, và launcher không chạy được; không loại chỉ vì `NoDisplay=true` (ẩn khỏi launcher menu không đồng nghĩa không dùng để mở file). Xác nhận khả năng mở loại file, không mặc định một app phù hợp chỉ vì nó có tên trong menu.
- [ ] Chạy `gio mime MIME` và `xdg-mime query default MIME` trong hai môi trường XDG thực hoặc mô phỏng đã ghi nhãn. Ghi rõ nếu hai query bất đồng hoặc công cụ lỗi. Với ZIP mẫu hợp lệ, dùng thêm `gio info -a standard::content-type -- "$sample"` và `xdg-mime query filetype "$sample"`; ghi riêng MIME của file trong ảnh nếu tiếp cận được.
- [ ] Tạo danh sách thay đổi theo quy tắc đã chốt. Soát TSV: không có target cho MIME không được hỗ trợ, installer, executable, URI scheme hay generic binary; danh sách riêng những MIME chỉ có một app phù hợp và những MIME không có app. Xác nhận không sinh thay đổi cho PNG/XLSX nếu query đúng.

### Task 2: Áp dụng override có thể hoàn tác

**Files:** Sửa `niri/.config/niri-mimeapps.list`; tạo/sửa `~/.config/kde-mimeapps.list` ngoài repo nếu phiên dùng desktop ID `KDE` và kiểm tra precedence xác nhận file có hiệu lực. Không có file cấu hình nào khác trong danh sách ghi.

**Interfaces:** Dùng hai cột target của TSV. Mỗi MIME thay đổi tạo/cập nhật đúng một dòng `mime=desktop-id;` trong `[Default Applications]` của phiên đó.

- [ ] Sao lưu nguyên byte file repo niri đang dùng vào thư mục chạy; với file KDE, sao lưu nếu đã có, nếu chưa thì ghi trạng thái `absent`. Lưu checksum hai file `mimeapps.list` dùng chung (hoặc trạng thái không tồn tại). Không dùng `git checkout`/`restore` để rollback vì sẽ làm mất thay đổi niri sẵn có.
- [ ] Tạo hai bản candidate ở thư mục scratch. Soát diff để bảo đảm chỉ có các dòng trong TSV được đổi; giữ nhóm mặc định và mọi dòng ngoài phạm vi. Trước khi ghi live, thử thứ tự ưu tiên trong XDG config sao chép, rồi kiểm tra candidate có `application/zip=org.kde.ark.desktop;` cho niri và `audio/flac=mpv.desktop;`, `audio/ogg=mpv.desktop;` cho cả hai nếu baseline còn sai.
- [ ] Áp dụng lần lượt niri rồi KDE, xác nhận query của từng phiên theo TSV ngay sau khi áp dụng. Nếu desktop-specific override của KDE không có hiệu lực, dừng phần KDE để xác định resolver; không tự chuyển sang sửa file dùng chung hoặc file của gói.
- [ ] Soát lại toàn bộ MIME đã đổi bằng query và so baseline của `inode/directory`, executable, installer, `application/octet-stream`, `.png`, `.xlsx`; checksum file dùng chung không đổi. Nếu thất bại, khôi phục nguyên byte file phiên đó từ bản sao (giữ symlink); nếu file KDE trước đó không tồn tại, chuyển file mới khỏi vị trí active vào thư mục backup và kiểm tra baseline lại.

### Task 3: Nghiệm thu nhấp đúp ở hai phiên

**Files:** File mẫu lành tính, đúng định dạng dưới thư mục scratch. Ghi `gui-verification.tsv` cạnh bản audit.

**Interfaces:** Mỗi dòng ghi `session\tfile_manager\tfixture\tdetected_mime\texpected_app\tactual_app\tresult`; `result` là `pass`, `fail` hoặc `pending`.

- [ ] Dùng ZIP hợp lệ, PNG, JPEG hoặc WebP, XLSX và clip/sample audio-video hợp lệ (FLAC, Ogg audio, MP4). Không dùng file trống chỉ đổi đuôi, URL/playlist từ internet hay file không rõ nguồn.
- [ ] Trong niri, thử Dolphin và Files; trong Plasma, thử Dolphin. Với mỗi file, kiểm tra default trên menu nếu có, nhấp đúp và xác nhận đúng app mở cửa sổ, hiển thị nội dung hoặc phát được. Nếu mpv phát audio nhưng không mở cửa sổ, ghi rõ MIME đã đúng nhưng kiểm thử GUI chưa đạt; không tự sửa `mpv.conf` hoặc desktop entry ngoài phạm vi. Khi đó trình phương án launcher cấp người dùng với `mpv --force-window=yes` để duyệt riêng.
- [ ] Nếu GUI lệch CLI, đối chiếu MIME trong thuộc tính file, môi trường XDG của tiến trình và phiên thực; mở lại cửa sổ sau khi lưu công việc, rồi thử lại. Không giết tiến trình hoặc refresh cấu hình KDE toàn cục chỉ để khớp query. Ghi cụ thể sai khác còn lại và hoàn tác override gây hồi quy.
- [ ] Ghi tổng kết theo phiên: các MIME đã đổi, mục đúng giữ nguyên, mục thiếu app/chưa chọn và kiểm thử còn chờ. Chỉ báo xong cho phiên đã thử nhấp đúp đạt; không đánh đồng kết quả từ CLI hoặc Bot Desktop với Plasma thật.
