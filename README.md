# C++20 & Raylib 5.5 Windows Setup (`cpp-setup`)

Bộ cài đặt nhanh một lệnh dành cho người mới bắt đầu học **Modern C++ (C++20/26)** và **Raylib 5.5** trên Windows — tự động tải, kiểm tra và cấu hình trọn bộ công cụ lập trình hoàn chỉnh, không cần cài thủ công từng bước.

One-command Windows bootstrapper for **Modern C++ (C++20/26)** and **Raylib 5.5** — sets up a complete, portable, ready-to-build development environment with zero manual configuration.

---

## 1. Cài Đặt Nhanh Vào Thư Mục Riêng `demo-dev` (Quick Install in CMD)

Trước khi tải, hãy tạo một thư mục riêng viết liền không dấu, không khoảng trắng (ASCII) trên ổ đĩa riêng — ví dụ **`D:\demo-dev`** (hoặc `C:\demo-dev`). **Tránh đặt ngoài `Desktop`** vì `Desktop` thường dính đồng bộ `OneDrive`, tên người dùng có dấu tiếng Việt hoặc khoảng trắng dễ làm công cụ C++ báo lỗi.

Mở thư mục **`demo-dev`** trong **File Explorer**, bấm vào **thanh địa chỉ (address bar)** trên cùng, gõ `cmd` rồi nhấn `Enter` để mở **Command Prompt (`cmd.exe`)** ngay tại thư mục đó. Tiếp theo, dán lệnh sau để tải `install-cpp-raylib.cmd` thẳng vào `demo-dev` (tránh cảnh báo trình duyệt khi tải file `.cmd`, tránh lỗi Notepad tự thêm UTF-8 BOM hoặc đuôi `.txt`):

```cmd
curl.exe -fLO https://raw.githubusercontent.com/trhanhtu/cpp-setup/main/install-cpp-raylib.cmd
```

Sau khi tải xong, chạy trực tiếp trong cùng cửa sổ CMD để cài đặt trọn bộ ngay trong `demo-dev` mà không sửa `PATH` hệ thống:

```cmd
install-cpp-raylib.cmd --root . --skip-path
```

*(Tùy chọn `--root .` cài gọn toàn bộ toolchain ngay trong thư mục `demo-dev` hiện tại; `--skip-path` không sửa biến môi trường hệ thống — khi lập trình chỉ cần mở `open-vscode.cmd` đã tạo sẵn.)*

### Bộ công cụ được cài đặt tự động (What Gets Installed)

Với `--root . --skip-path`, script cài đặt gọn gàng ngay trong thư mục hiện tại (ví dụ `demo-dev\`). Nếu chạy không truyền `--root`, mặc định script cài vào `D:\dev\` (hoặc `C:\dev\` nếu máy không có ổ `D:`):

| Thành phần (Component) | Chi tiết (Details) |
| :--- | :--- |
| **`w64devkit`** | Trình biên dịch **GCC** (hỗ trợ `-std=c++20` / `-std=c++26`), `make`, và trình gỡ lỗi **`gdb`** |
| **`Portable VS Code`** | Visual Studio Code bản Portable độc lập (không đụng cài đặt VS Code có sẵn nếu có) |
| **`open-vscode.cmd`** | File khởi chạy Portable VS Code đã nối sẵn `PATH` cục bộ cho `g++`, `gdb`, `make` (không cần sửa `PATH` hệ thống) |
| **`ms-vscode.cpptools`** | Extension C/C++ chính thức cho IntelliSense, build và debug |
| **`raylib 5.5`** | Thư viện đồ họa/game **Raylib 5.5** pre-built headers & static/shared libs |
| **`.vscode/` Configs** | Cấu hình sẵn `tasks.json` (**`Ctrl+Shift+B`** để build) và `launch.json` (**`F5`** để debug) |
| **`raylib-starter\`** | Dự án mẫu (`main.cpp`) sẵn sàng mở qua `open-vscode.cmd`, bấm `F5` là chạy ngay cửa sổ Raylib |

---

## 2. Hệ Điều Hành Hỗ Trợ (Supported OS Matrix)

| Hệ điều hành / Kiến trúc | Mức độ hỗ trợ (Support Tier) | Ghi chú (Notes) |
| :--- | :--- | :--- |
| **Windows 10 / 11 (x64)** | **Primary-Verified** (Khuyên dùng & đã kiểm thử đầy đủ) | Hỗ trợ đầy đủ `curl.exe`, TLS 1.2+, `w64devkit` x64, Portable VS Code & Raylib 5.5 |
| **Windows 10 / 11 (x86)** | **Best-Effort** (Hỗ trợ tốt nhất có thể, chưa kiểm thử đầy đủ) | Tự chọn gói toolchain tương thích x86 |
| **Windows 7 SP1 – 8.1** | **Best-Effort** (Hỗ trợ tốt nhất có thể, chưa kiểm thử đầy đủ) | Yêu cầu bật TLS 1.2 & PowerShell 2.0+; dùng gói fallback phù hợp |

---

## 3. Tùy Chọn Nâng Cao (Useful Flags)

```cmd
:: Cài gọn ngay tại thư mục hiện tại (ví dụ demo-dev) và không sửa PATH hệ thống (khuyên dùng)
install-cpp-raylib.cmd --root . --skip-path

:: Kiểm tra môi trường (OS, TLS 1.2, ổ đĩa, khóa tiến trình) không thay đổi file
install-cpp-raylib.cmd --check-only

:: Xem trước kế hoạch cài đặt (dry-run)
install-cpp-raylib.cmd --dry-run

:: Cài vào thư mục tùy chọn (ASCII, không khoảng trắng)
install-cpp-raylib.cmd --root C:\dev

:: Xem toàn bộ tùy chọn
install-cpp-raylib.cmd --help
```

---

## 4. Tự Biên Dịch `raylib-starter/main.cpp` (Manual Build Check)

Sau khi cài đặt xong, chạy **`open-vscode.cmd`** (hoặc mở `raylib-starter\open-vscode.cmd`) rồi nhấn **`F5`** (hoặc **`Ctrl+Shift+B`**), hoặc biên dịch trực tiếp trong CMD ngay tại thư mục `demo-dev`:

```cmd
w64devkit\bin\g++ -std=c++20 raylib-starter\main.cpp -Iraylib\include -Lraylib\lib -lraylib -lopengl32 -lgdi32 -lwinmm -o app.exe
app.exe
```
