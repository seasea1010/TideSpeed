#include "session_end_channel.h"

#include <windows.h>

SessionEndChannel::SessionEndChannel(flutter::BinaryMessenger* messenger)
    : channel_(std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, "tidespeed/session_end",
          &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<flutter::EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        if (call.method_name() == "sealDone") {
          seal_done_ = true;
          result->Success();
        } else {
          result->NotImplemented();
        }
      });
}

SessionEndChannel::~SessionEndChannel() = default;

void SessionEndChannel::NotifySessionEnding() {
  seal_done_ = false;
  channel_->InvokeMethod("sessionEnding", nullptr);
}

void SessionEndChannel::WaitForSealDone(unsigned int timeout_ms) {
  if (seal_done_ || waiting_) {
    return;
  }
  waiting_ = true;
  const ULONGLONG deadline = GetTickCount64() + timeout_ms;
  while (!seal_done_ && GetTickCount64() < deadline) {
    // The seal runs on the Dart side; its completion arrives as a
    // platform message, so pump while waiting instead of blocking
    // the message loop outright.
    MsgWaitForMultipleObjects(0, nullptr, FALSE, 50, QS_ALLINPUT);
    MSG msg;
    while (PeekMessage(&msg, nullptr, 0, 0, PM_REMOVE)) {
      TranslateMessage(&msg);
      DispatchMessage(&msg);
    }
  }
  waiting_ = false;
}
