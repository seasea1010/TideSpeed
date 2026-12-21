#ifndef RUNNER_SESSION_END_CHANNEL_H_
#define RUNNER_SESSION_END_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>

// MethodChannel "tidespeed/session_end": forwards OS shutdown/logoff
// (WM_QUERYENDSESSION) to Dart so the browser profile can be sealed
// before the process is terminated, and waits briefly in
// WM_ENDSESSION for Dart's "sealDone" reply.
class SessionEndChannel {
 public:
  explicit SessionEndChannel(flutter::BinaryMessenger* messenger);
  ~SessionEndChannel();

  SessionEndChannel(const SessionEndChannel&) = delete;
  SessionEndChannel& operator=(const SessionEndChannel&) = delete;

  // Asks Dart to seal the browser profile. Non-blocking.
  void NotifySessionEnding();

  // Pumps messages until Dart replies "sealDone" or the timeout
  // passes. Called from WM_ENDSESSION; Windows only grants a short
  // window before terminating the process, so keep this bounded.
  void WaitForSealDone(unsigned int timeout_ms);

 private:
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  bool seal_done_ = false;
  bool waiting_ = false;
};

#endif  // RUNNER_SESSION_END_CHANNEL_H_
