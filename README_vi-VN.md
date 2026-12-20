> **Tidespeed** (tên mã: seaspeed) là bản fork của [Gopeed](https://github.com/GopeedLab/gopeed) của GopeedLab, với giao diện tiếng Nhật được sửa toàn diện, chủ đề giao diện được làm mới và các giá trị mặc định khi tải xuống được tăng cường. Ghi công cho Gopeed gốc và giấy phép GPL-3.0 vẫn được giữ nguyên bên dưới. Tên và biểu tượng Tidespeed không thuộc phạm vi GPL-3.0; vui lòng không sử dụng cho sản phẩm hoặc bản phân phối khác khi chưa được phép. Khi phân phối lại, phải giữ thông báo ghi nguồn trong [NOTICE.md](NOTICE.md).

# [![](_docs/img/banner.svg)](https://github.com/seasea1010/TideSpeed)

[![Trạng thái kiểm tra](https://github.com/seasea1010/TideSpeed/workflows/test/badge.svg)](https://github.com/seasea1010/TideSpeed/actions?query=workflow%3Atest)
[![Phiên bản](https://img.shields.io/github/release/seasea1010/TideSpeed.svg)](https://github.com/seasea1010/TideSpeed/releases)
[![Tải về](https://img.shields.io/github/downloads/seasea1010/TideSpeed/total.svg)](https://github.com/seasea1010/TideSpeed/releases)

[Tải&nbsp;xuống](https://github.com/seasea1010/TideSpeed/releases)&nbsp;|&ensp;[English](/README.md)&nbsp;· [中文](/README_zh-CN.md)&nbsp;· [日本語](/README_ja-JP.md)&nbsp;· [正體中文](/README_zh-TW.md)&nbsp;· **Tiếng&nbsp;Việt**

## 🚀 Giới thiệu

**Tidespeed là trình quản lý tải xuống hiện đại, tốc độ cao dành cho máy tính, thiết bị di động và web.** Tidespeed miễn phí, mã nguồn mở và hỗ trợ **HTTP, FTP, HLS, tệp BitTorrent, liên kết magnet và ed2k**.

## ✨ Tính năng chính

- ⚡ **Tải xuống tốc độ cao** — kết hợp nhiều tác vụ, truyền HTTP phân đoạn qua nhiều kết nối và tải BitTorrent P2P để tận dụng tối đa băng thông.
- 🧲 **Đa giao thức** — tải qua HTTP/HTTPS, FTP/FTPS/FTPES, HLS hoặc dùng tệp BitTorrent, liên kết magnet và ed2k. FTP hỗ trợ tải tệp và thư mục. HLS ghép các phân đoạn của danh sách phát `.m3u8` theo yêu cầu thành một tệp có thể phát.
- 🌱 **Bộ công cụ BT đầy đủ** — hỗ trợ khám phá Peer qua DHT, truyền tải uTP, Web Seed, chọn tệp, quản lý tracker (bao gồm tracker WebTorrent), xem Peer/mảnh và kiểm soát seed theo tỷ lệ hoặc thời gian.
- 📋 **Quản lý tác vụ thực tế** — tạm dừng, tiếp tục, thử lại, thao tác hàng loạt, tìm kiếm, bộ lọc, danh mục và khôi phục khi khởi động.
- 🪶 **Trải nghiệm native gọn nhẹ** — giao diện chính được Flutter kết xuất native. Không Electron. Không vỏ bọc WebView. Kích thước nhỏ hơn, ít tốn tài nguyên hơn và phản hồi nhanh hơn.
- 💻 **Đa nền tảng** — Windows, macOS, Linux, Android, iOS, Web, Docker và QNAP.
- 🎨 **Giao diện tùy biến** — hỗ trợ chế độ theo hệ thống, sáng, tối và 8 màu nhấn.
- 📐 **Bố cục thích ứng** — danh sách tác vụ, điều hướng, cài đặt và màn hình chi tiết tự điều chỉnh cho điện thoại, máy tính bảng và cửa sổ desktop có thể thay đổi kích thước.
- 🗣️ **Hơn 20 ngôn ngữ giao diện** — gồm tiếng Việt, tiếng Anh, tiếng Trung giản thể và phồn thể, tiếng Nhật, tiếng Hàn cùng nhiều ngôn ngữ khác.
- 🌐 **Tích hợp trình duyệt** — gửi tải xuống từ Chrome, Edge, Firefox và các trình duyệt tương thích sang Tidespeed.
- 🧩 **Tiện ích JavaScript** — thêm nguồn tải từ nền tảng video, kho mô hình AI, lưu trữ đám mây và nhiều dịch vụ khác.
- 🎬 **FFmpeg tích hợp** — tiện ích JavaScript có thể dùng môi trường WebAssembly đi kèm Tidespeed để ghép luồng hình ảnh và âm thanh riêng biệt mà không cần mã hóa lại.
- 🤖 **Tích hợp AI** — cung cấp giao diện MCP (tên máy chủ: `tidespeed`) để kết nối với các AI Agent tương thích và tạo, kiểm tra hoặc quản lý tác vụ tải xuống bằng ngôn ngữ tự nhiên.
- 🔌 **Giao diện mở** — REST API, CLI, Web UI có xác thực, webhook và script sau khi tải.
- 🛠️ **Công cụ tích hợp** — Header/User-Agent tùy chỉnh, proxy, mirror GitHub, thông báo và tự động giải nén.

## 🤖 Tích hợp AI

Sau khi kết nối Tidespeed với AI Agent, bạn có thể quản lý tải xuống bằng ngôn ngữ tự nhiên. Tên máy chủ MCP là `tidespeed`; khi cần mã thông báo API, hãy truyền qua biến môi trường `TIDESPEED_API_TOKEN`. Ví dụ, hãy nói với AI Agent:

> Hãy tải xuống phiên bản Tidespeed mới nhất dành cho Windows

| Tool | Mô tả |
| --- | --- |
| `resolve_task` | Phân tích URL hoặc URI tải xuống và trả về thông tin tài nguyên cùng danh sách tệp trước khi tạo tác vụ. |
| `create_task` | Tạo và bắt đầu tác vụ từ ID tài nguyên đã phân tích hoặc từ yêu cầu tải xuống trực tiếp. |
| `list_tasks` | Liệt kê tác vụ và có thể lọc theo ID hoặc trạng thái. |
| `get_task` | Lấy yêu cầu, tài nguyên, tùy chọn và tiến độ hiện tại của một tác vụ. |
| `get_task_status` | Lấy trạng thái chạy rút gọn và tiến độ của từng tệp trong một tác vụ. |
| `get_task_stats` | Lấy số liệu thống kê theo giao thức, gồm kết nối HTTP hoặc Peer và dữ liệu seed của BitTorrent. |
| `pause_task` | Tạm dừng tác vụ. |
| `continue_task` | Tiếp tục tác vụ đã tạm dừng hoặc bị lỗi. |
| `delete_task` | Xóa tác vụ và có thể xóa cả các tệp đã tải xuống. |
| `list_extensions`, `get_extension` | Xem phiên bản, trạng thái bật và các tùy chọn của tiện ích đã cài đặt. |
| `install_extension` | Cài đặt từ URL kho Git (có thể thêm `#thư-mục-con`) hoặc đường dẫn tuyệt đối đến thư mục phát triển trên máy chạy Tidespeed. |
| `set_extension_enabled`, `update_extension_settings` | Bật, tắt tiện ích hoặc thay đổi từng tùy chọn trong manifest. |
| `check_extension_update`, `update_extension` | Kiểm tra và cài đặt bản cập nhật từ kho Git trong manifest. |
| `uninstall_extension` | Gỡ tiện ích và xóa dữ liệu đã lưu. Mã nguồn trong thư mục phát triển được giữ lại. |

Khi phát triển, hãy biên dịch tiện ích nếu cần rồi gọi `install_extension` với đường dẫn tuyệt đối đến thư mục dự án trên máy chạy Tidespeed, ví dụ `{"path":"/work/tidespeed-extension-album"}`. Để cài từ kho Git, truyền `{"url":"https://github.com/owner/repository#extensions/album"}`.

Sau khi cài đặt, dùng mã định danh vừa nhận để gọi `get_extension`. Với tiện ích phân tích liên kết, gọi `resolve_task` với một URL mẫu và kiểm tra các tệp trả về.

## ⬇️ Tải về

- [GitHub Releases](https://github.com/seasea1010/TideSpeed/releases)

### 🛠️ Công cụ dòng lệnh

Tải tệp `tidespeed-cli-v<version>-<platform>-<arch>.zip` từ GitHub Releases, giải nén rồi chạy `tidespeed` (trên Windows là `tidespeed.exe`). Máy Mac Intel dùng `macos-amd64`, còn Apple Silicon dùng `macos-arm64`.

```sh
tidespeed -D ./downloads https://example.com/demo.zip
tidespeed resolve --extension ./my-extension https://example.com/page
tidespeed --extension ./my-extension -D ./downloads --format json https://example.com/page
tidespeed ext eval -e 'gopeed.host.env.version'
```

Khi tải, CLI hiển thị tiến trình. Dùng `resolve` để xem trước danh sách tệp. Truyền thư mục chứa `manifest.json` vào `--extension`. Thêm `--format json` để lấy kết quả phân tích hoặc đường dẫn và kích thước của các tệp đã tải.

Dùng `--proxy http://127.0.0.1:7890` để đặt proxy cho cả quá trình phân tích và tải xuống. Tiện ích cần WebView có thể kết nối dịch vụ bên ngoài qua `--webview-provider rpc`. Chạy `tidespeed --help` để xem các tùy chọn.

## 👨‍💻 Phát triển

Ứng dụng Flutter nằm trong `ui/flutter`. Windows, macOS và Linux gọi lõi Go qua Dart FFI. Android và iOS dùng kênh nền tảng và gomobile. Flutter Web dùng REST API của Go. Ứng dụng native cũng có thể bật API này để tích hợp với công cụ bên ngoài.

### 🌍 Môi trường phát triển

1. Go 1.27.4
2. Flutter 3.41.6

### 📋 Sao chép kho mã nguồn

```bash
git clone git@github.com:seasea1010/TideSpeed.git
```

### 🤝 Đóng góp

Vui lòng tham khảo [CONTRIBUTING_vi-VN.md](/CONTRIBUTING_vi-VN.md)

### 🏗️ Xây dựng

#### Desktop

Trước tiên, bạn cần cấu hình môi trường theo tài liệu chính thức của [Tài liệu trang web máy tính để bàn Flutter](https://docs.flutter.dev/development/platform-integration/desktop), sau đó bạn cần đảm bảo môi trường cgo được thiết lập đúng. Để biết hướng dẫn chi tiết về cách thiết lập môi trường cgo, vui lòng tham khảo các tài liệu tương ứng có sẵn trực tuyến.

command:

- windows

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/windows/libgopeed.dll github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build windows
```

- macos

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/macos/Frameworks/libgopeed.dylib github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build macos
```

- linux

```bash
go build -tags nosqlite -ldflags="-w -s" -buildmode=c-shared -o ui/flutter/linux/bundle/lib/libgopeed.so github.com/GopeedLab/gopeed/bind/desktop
cd ui/flutter
flutter build linux
```

#### Mobile

Giống như trước đây, bạn cũng cần chuẩn bị môi trường `cgo` và sau đó cài đặt `gomobile`:

```bash
go install golang.org/x/mobile/cmd/gomobile@latest
go get golang.org/x/mobile/bind
gomobile init
```

command:

- android

```bash
gomobile bind -tags nosqlite -ldflags="-w -s -checklinkname=0" -o ui/flutter/android/app/libs/libgopeed.aar -target=android -androidapi 21 -javapkg="com.gopeed" github.com/GopeedLab/gopeed/bind/mobile
cd ui/flutter
flutter build apk
```

- ios

```bash
gomobile bind -tags nosqlite -ldflags="-w -s" -o ui/flutter/ios/Frameworks/Libgopeed.xcframework -target=ios github.com/GopeedLab/gopeed/bind/mobile
cd ui/flutter
flutter build ios --no-codesign
```

#### Web

command:

```bash
cd ui/flutter
flutter build web
cd ../../
rm -rf cmd/web/dist
cp -r ui/flutter/build/web cmd/web/dist
CGO_ENABLED=0 go build -tags nosqlite,web -ldflags="-s -w" -o bin/ github.com/GopeedLab/gopeed/cmd/web
```

## ❤️ Tín dụng

Tidespeed dựa trên [Gopeed](https://github.com/GopeedLab/gopeed) của GopeedLab. Phần ghi công dưới đây dành cho dự án Gopeed gốc.

### Người đóng góp

<a href="https://github.com/GopeedLab/gopeed/graphs/contributors">
  <img src="https://contrib.rocks/image?repo=GopeedLab/gopeed" />
</a>

### JetBrains

JetBrains đã hỗ trợ dự án Gopeed gốc bằng giấy phép miễn phí.

[![goland](_docs/img/goland.svg)](https://www.jetbrains.com/?from=gopeed)

## Giấy phép

[GPLv3](LICENSE)
