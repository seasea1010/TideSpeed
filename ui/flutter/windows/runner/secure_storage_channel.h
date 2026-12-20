#ifndef RUNNER_SECURE_STORAGE_CHANNEL_H_
#define RUNNER_SECURE_STORAGE_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <memory>

// MethodChannel "tidespeed/secure_storage": encrypt/decrypt small secrets
// (base64 in/out) with a non-exportable RSA key held in the TPM via the
// Microsoft Platform Crypto Provider (NCrypt). Falls back to DPAPI
// (CryptProtectData) when no TPM/provider is available.
//
// Note: WebView2's own cookie store cannot be re-encrypted by the app; it
// is already encrypted by the OS with DPAPI. This channel only protects
// data the app itself persists (browser state, future tokens).
class SecureStorageChannel {
 public:
  explicit SecureStorageChannel(flutter::BinaryMessenger* messenger);
  ~SecureStorageChannel();

  SecureStorageChannel(const SecureStorageChannel&) = delete;
  SecureStorageChannel& operator=(const SecureStorageChannel&) = delete;

 private:
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
};

#endif  // RUNNER_SECURE_STORAGE_CHANNEL_H_
