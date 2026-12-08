# C++20 & Raylib 5.5 Windows Setup (`cpp-setup`)

Bộ cài đặt nhanh một lệnh dành cho người mới bắt đầu học **Modern C++ (C++20/26)** và **Raylib 5.5** trên Windows — tự động tải, kiểm tra và cấu hình trọn bộ công cụ lập trình hoàn chỉnh, không cần cài thủ công từng bước.

One-command Windows bootstrapper for **Modern C++ (C++20/26)** and **Raylib 5.5** — sets up a complete, portable, ready-to-build development environment with zero manual configuration.

---

## 1. Cài Đặt Nhanh 1 Lệnh (Quick 1-Line Install in CMD)

Mở **Command Prompt (`cmd.exe`)** (nhấn `Win + R`, gõ `cmd`, nhấn `Enter`) và dán lệnh sau để tải `install-cpp-raylib.cmd` thẳng về Desktop (tránh cảnh báo trình duyệt khi tải file `.cmd`, tránh lỗi Notepad tự thêm UTF-8 BOM hoặc đuôi `.txt`):

```cmd
curl.exe -L -o "%USERPROFILE%\Desktop\install-cpp-raylib.cmd" "https://raw.githubusercontent.com/trhanhtu/cpp-setup/main/install-cpp-raylib.cmd"
```

Sau khi tải xong, bạn chỉ cần **double-click `install-cpp-raylib.cmd` trên Desktop** hoặc chạy trực tiếp trong CMD:

```cmd
"%USERPROFILE%\Desktop\install-cpp-raylib.cmd"
```

### Bộ công cụ được cài đặt tự động (What Gets Installed)

Mặc định script cài đặt gọn gàng vào `D:\dev\` (hoặc `C:\dev\` nếu máy không có ổ `D:` — bạn có thể đổi bằng `--root <dir>`):

| Thành phần (Component) | Chi tiết (Details) |
| :--- | :--- |
| **`w64devkit`** | Trình biên dịch **GCC** (hỗ trợ `-std=c++20` / `-std=c++26`), `make`, và trình gỡ lỗi **`gdb`** |
| **`Portable VS Code`** | Visual Studio Code bản Portable độc lập (không đụng cài đặt VS Code có sẵn nếu có) |
| **`ms-vscode.cpptools`** | Extension C/C++ chính thức cho IntelliSense, build và debug |
| **`raylib 5.5`** | Thư viện đồ họa/game **Raylib 5.5** pre-built headers & static/shared libs |
| **`.vscode/` Configs** | Cấu hình sẵn `tasks.json` (**`Ctrl+Shift+B`** để build) và `launch.json` (**`F5`** để debug) |
| **`D:\dev\raylib-starter\`** | Dự án mẫu (`main.cpp`) sẵn sàng mở trong VS Code, bấm `F5` là chạy ngay cửa sổ Raylib |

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

Sau khi cài đặt xong, mở dự án mẫu tại `D:\dev\raylib-starter\` trong Portable VS Code và nhấn **`F5`** (hoặc **`Ctrl+Shift+B`**), hoặc biên dịch trực tiếp bằng CMD:

```cmd
g++ -std=c++20 raylib-starter\main.cpp -ID:\dev\raylib\include -LD:\dev\raylib\lib -lraylib -lopengl32 -lgdi32 -lwinmm -o app.exe
app.exe
```
