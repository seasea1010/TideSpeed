#include "flutter_window.h"

#include <optional>

#include <windows.h>

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  secure_storage_channel_ = std::make_unique<SecureStorageChannel>(
      flutter_controller_->engine()->messenger());
  session_end_channel_ = std::make_unique<SessionEndChannel>(
      flutter_controller_->engine()->messenger());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  // Dart's window_manager bootstrap decides whether the main window should be
  // shown. This preserves --hidden startup for tray/autostart launches.
  flutter_controller_->engine()->SetNextFrameCallback([&]() {});

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  session_end_channel_ = nullptr;
  secure_storage_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_QUERYENDSESSION:
      // OS shutdown/logoff: ask Dart to seal the browser profile
      // now, and tell Windows why we need a moment. WM_ENDSESSION
      // below waits (bounded) for the seal to finish.
      // Reason text: "encrypting the browser profile" (unicode
      // escapes keep this source-charset independent).
      ShutdownBlockReasonCreate(
          hwnd,
          L"\u30D6\u30E9\u30A6\u30B6\u306E\u30D7\u30ED\u30D5\u30A1"
          L"\u30A4\u30EB\u3092\u6697\u53F7\u5316\u3057\u3066\u3044"
          L"\u307E\u3059");
      if (session_end_channel_) {
        session_end_channel_->NotifySessionEnding();
      }
      return TRUE;
    case WM_ENDSESSION:
      if (wparam && session_end_channel_) {
        session_end_channel_->WaitForSealDone(4000);
      }
      ShutdownBlockReasonDestroy(hwnd);
      return 0;
    case WM_FONTCHANGE:
      if (flutter_controller_ && flutter_controller_->engine()) {
        flutter_controller_->engine()->ReloadSystemFonts();
      }
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
