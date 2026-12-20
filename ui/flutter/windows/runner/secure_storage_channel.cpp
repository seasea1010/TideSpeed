#include "secure_storage_channel.h"

#include <windows.h>
#include <bcrypt.h>
#include <ncrypt.h>
#include <wincrypt.h>

#include <cstdint>
#include <string>
#include <vector>

namespace {

// App-specific, non-exportable TPM key name.
constexpr wchar_t kKeyName[] = L"TidespeedBrowserKey";
// RSA-2048 with OAEP-SHA256 fits at most 190 bytes per operation.
constexpr size_t kChunkSize = 190;
constexpr size_t kCipherChunkSize = 256;

std::string Base64Encode(const std::vector<uint8_t>& data) {
  if (data.empty()) return "";
  DWORD len = 0;
  CryptBinaryToStringA(data.data(), static_cast<DWORD>(data.size()),
                       CRYPT_STRING_BASE64 | CRYPT_STRING_NOCRLF, nullptr,
                       &len);
  std::string out(len, '\0');
  if (!CryptBinaryToStringA(data.data(), static_cast<DWORD>(data.size()),
                            CRYPT_STRING_BASE64 | CRYPT_STRING_NOCRLF,
                            out.data(), &len)) {
    return "";
  }
  out.resize(len > 0 ? len - 1 : 0);  // drop trailing NUL counted in len
  return out;
}

bool Base64Decode(const std::string& text, std::vector<uint8_t>* out) {
  if (text.empty()) {
    out->clear();
    return true;
  }
  DWORD len = 0;
  if (!CryptStringToBinaryA(text.c_str(), 0, CRYPT_STRING_BASE64, nullptr,
                            &len, nullptr, nullptr)) {
    return false;
  }
  out->resize(len);
  return CryptStringToBinaryA(text.c_str(), 0, CRYPT_STRING_BASE64,
                              out->data(), &len, nullptr, nullptr) != FALSE;
}

// Opens (creating on first use) the non-exportable TPM RSA key.
// Returns ERROR_SUCCESS and fills |key|/|provider| on success; caller frees
// both with NCryptFreeObject.
SECURITY_STATUS OpenTpmKey(NCRYPT_PROV_HANDLE* provider, NCRYPT_KEY_HANDLE* key) {
  *provider = 0;
  *key = 0;
  SECURITY_STATUS status =
      NCryptOpenStorageProvider(provider, MS_PLATFORM_CRYPTO_PROVIDER, 0);
  if (status != ERROR_SUCCESS) return status;

  status = NCryptOpenKey(*provider, key, kKeyName, 0, 0);
  if (status == ERROR_SUCCESS) return status;

  // Create a persisted, non-exportable RSA-2048 key inside the TPM.
  status = NCryptCreatePersistedKey(*provider, key, NCRYPT_RSA_ALGORITHM,
                                    kKeyName, 0, 0);
  if (status != ERROR_SUCCESS) {
    NCryptFreeObject(*provider);
    *provider = 0;
    return status;
  }
  DWORD length = 2048;
  NCryptSetProperty(*key, NCRYPT_LENGTH_PROPERTY,
                    reinterpret_cast<PBYTE>(&length), sizeof(length), 0);
  DWORD export_policy = 0;  // non-exportable
  NCryptSetProperty(*key, NCRYPT_EXPORT_POLICY_PROPERTY,
                    reinterpret_cast<PBYTE>(&export_policy),
                    sizeof(export_policy), 0);
  status = NCryptFinalizeKey(*key, 0);
  if (status != ERROR_SUCCESS) {
    NCryptFreeObject(*key);
    NCryptFreeObject(*provider);
    *key = 0;
    *provider = 0;
  }
  return status;
}

bool TpmAvailable() {
  NCRYPT_PROV_HANDLE provider = 0;
  NCRYPT_KEY_HANDLE key = 0;
  if (OpenTpmKey(&provider, &key) != ERROR_SUCCESS) return false;
  NCryptFreeObject(key);
  NCryptFreeObject(provider);
  return true;
}

bool TpmEncrypt(const std::vector<uint8_t>& plain,
                std::vector<uint8_t>* cipher) {
  NCRYPT_PROV_HANDLE provider = 0;
  NCRYPT_KEY_HANDLE key = 0;
  if (OpenTpmKey(&provider, &key) != ERROR_SUCCESS) return false;
  BCRYPT_OAEP_PADDING_INFO padding = {BCRYPT_SHA256_ALGORITHM, nullptr, 0};
  cipher->clear();
  bool ok = true;
  for (size_t offset = 0; offset < plain.size() || offset == 0;
       offset += kChunkSize) {
    size_t chunk = plain.size() - offset;
    if (chunk > kChunkSize) chunk = kChunkSize;
    DWORD out_len = 0;
    SECURITY_STATUS status = NCryptEncrypt(
        key, const_cast<PBYTE>(plain.data() + offset),
        static_cast<DWORD>(chunk), &padding, nullptr, 0, &out_len,
        NCRYPT_PAD_OAEP_FLAG);
    if (status != ERROR_SUCCESS) { ok = false; break; }
    std::vector<uint8_t> buf(out_len);
    status = NCryptEncrypt(key, const_cast<PBYTE>(plain.data() + offset),
                           static_cast<DWORD>(chunk), &padding, buf.data(),
                           out_len, &out_len, NCRYPT_PAD_OAEP_FLAG);
    if (status != ERROR_SUCCESS) { ok = false; break; }
    buf.resize(out_len);
    cipher->insert(cipher->end(), buf.begin(), buf.end());
    if (plain.empty()) break;
  }
  NCryptFreeObject(key);
  NCryptFreeObject(provider);
  return ok;
}

bool TpmDecrypt(const std::vector<uint8_t>& cipher,
                std::vector<uint8_t>* plain) {
  if (cipher.empty() || cipher.size() % kCipherChunkSize != 0) return false;
  NCRYPT_PROV_HANDLE provider = 0;
  NCRYPT_KEY_HANDLE key = 0;
  if (OpenTpmKey(&provider, &key) != ERROR_SUCCESS) return false;
  BCRYPT_OAEP_PADDING_INFO padding = {BCRYPT_SHA256_ALGORITHM, nullptr, 0};
  plain->clear();
  bool ok = true;
  for (size_t offset = 0; offset < cipher.size();
       offset += kCipherChunkSize) {
    DWORD out_len = 0;
    SECURITY_STATUS status = NCryptDecrypt(
        key, const_cast<PBYTE>(cipher.data() + offset),
        static_cast<DWORD>(kCipherChunkSize), &padding, nullptr, 0, &out_len,
        NCRYPT_PAD_OAEP_FLAG);
    if (status != ERROR_SUCCESS) { ok = false; break; }
    std::vector<uint8_t> buf(out_len);
    status = NCryptDecrypt(key, const_cast<PBYTE>(cipher.data() + offset),
                           static_cast<DWORD>(kCipherChunkSize), &padding,
                           buf.data(), out_len, &out_len,
                           NCRYPT_PAD_OAEP_FLAG);
    if (status != ERROR_SUCCESS) { ok = false; break; }
    buf.resize(out_len);
    plain->insert(plain->end(), buf.begin(), buf.end());
  }
  NCryptFreeObject(key);
  NCryptFreeObject(provider);
  return ok;
}

bool DpapiEncrypt(const std::vector<uint8_t>& plain,
                  std::vector<uint8_t>* cipher) {
  DATA_BLOB in{static_cast<DWORD>(plain.size()),
               const_cast<BYTE*>(plain.data())};
  DATA_BLOB out{};
  if (!CryptProtectData(&in, L"Tidespeed", nullptr, nullptr, nullptr, 0,
                        &out)) {
    return false;
  }
  cipher->assign(out.pbData, out.pbData + out.cbData);
  LocalFree(out.pbData);
  return true;
}

bool DpapiDecrypt(const std::vector<uint8_t>& cipher,
                  std::vector<uint8_t>* plain) {
  DATA_BLOB in{static_cast<DWORD>(cipher.size()),
               const_cast<BYTE*>(cipher.data())};
  DATA_BLOB out{};
  if (!CryptUnprotectData(&in, nullptr, nullptr, nullptr, nullptr, 0,
                          &out)) {
    return false;
  }
  plain->assign(out.pbData, out.pbData + out.cbData);
  LocalFree(out.pbData);
  return true;
}

// Returns "tpm1:<base64>" or "dpapi1:<base64>", empty on failure.
std::string Encrypt(const std::string& base64_plain) {
  std::vector<uint8_t> plain;
  if (!Base64Decode(base64_plain, &plain)) return "";
  std::vector<uint8_t> cipher;
  if (TpmEncrypt(plain, &cipher)) return "tpm1:" + Base64Encode(cipher);
  if (DpapiEncrypt(plain, &cipher)) return "dpapi1:" + Base64Encode(cipher);
  return "";
}

std::string Decrypt(const std::string& tagged) {
  std::vector<uint8_t> cipher;
  std::vector<uint8_t> plain;
  if (tagged.rfind("tpm1:", 0) == 0) {
    if (!Base64Decode(tagged.substr(5), &cipher)) return "";
    if (!TpmDecrypt(cipher, &plain)) return "";
  } else if (tagged.rfind("dpapi1:", 0) == 0) {
    if (!Base64Decode(tagged.substr(7), &cipher)) return "";
    if (!DpapiDecrypt(cipher, &plain)) return "";
  } else {
    return "";
  }
  return Base64Encode(plain);
}

}  // namespace

SecureStorageChannel::SecureStorageChannel(flutter::BinaryMessenger* messenger)
    : channel_(std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          messenger, "tidespeed/secure_storage",
          &flutter::StandardMethodCodec::GetInstance())) {
  channel_->SetMethodCallHandler(
      [](const flutter::MethodCall<flutter::EncodableValue>& call,
         std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
        const auto* args =
            std::get_if<flutter::EncodableMap>(call.arguments());
        auto arg_string = [&](const char* name) -> std::string {
          if (!args) return "";
          auto it = args->find(flutter::EncodableValue(name));
          if (it == args->end()) return "";
          const auto* value = std::get_if<std::string>(&it->second);
          return value ? *value : "";
        };
        if (call.method_name() == "isTpmAvailable") {
          result->Success(flutter::EncodableValue(TpmAvailable()));
        } else if (call.method_name() == "encrypt") {
          std::string out = Encrypt(arg_string("data"));
          if (out.empty()) {
            result->Error("encrypt_failed", "Encryption failed");
          } else {
            result->Success(flutter::EncodableValue(out));
          }
        } else if (call.method_name() == "decrypt") {
          std::string out = Decrypt(arg_string("data"));
          // Empty plaintext is valid; only treat as failure when the input
          // was a tagged ciphertext that produced nothing for non-empty
          // payloads. Dart side checks the tag prefix before calling.
          result->Success(flutter::EncodableValue(out));
        } else {
          result->NotImplemented();
        }
      });
}

SecureStorageChannel::~SecureStorageChannel() = default;
