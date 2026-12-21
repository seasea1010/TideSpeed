#include "crash_handler.h"

#include <strsafe.h>

#include <cstdint>
#include <cstring>
#include <filesystem>
#include <string>
#include <system_error>

namespace {

HANDLE crash_log = INVALID_HANDLE_VALUE;
volatile LONG recording = 0;

void WriteLog(const char* text) {
  if (crash_log == INVALID_HANDLE_VALUE) return;
  DWORD written = 0;
  WriteFile(crash_log, text, static_cast<DWORD>(strlen(text)), &written,
            nullptr);
  FlushFileBuffers(crash_log);
}

LONG WINAPI UnhandledException(EXCEPTION_POINTERS* exception) {
  RecordNativeCrash(exception);
  // Terminate without invoking Windows Error Reporting: no fault
  // dialog and no WER crash dump containing process memory (cookies,
  // tokens). The text log line above is all that is kept. WER is also
  // excluded for this executable in ApplyProcessHardening as a
  // backstop in case another filter is installed later.
  return EXCEPTION_EXECUTE_HANDLER;
}

LONG CALLBACK FatalCallbackException(EXCEPTION_POINTERS* exception) {
  // Windows can terminate on this callback exception without invoking the
  // process's unhandled filter. Ignore ordinary first-chance exceptions (Go,
  // Dart and plugins may handle those) and observe only this fatal status.
  if (exception->ExceptionRecord->ExceptionCode == 0xC000041D) {
    RecordNativeCrash(exception);
  }
  return EXCEPTION_CONTINUE_SEARCH;
}

}  // namespace

LONG RecordNativeCrash(EXCEPTION_POINTERS* exception) {
  if (!exception || InterlockedCompareExchange(&recording, 1, 0) != 0) {
    return EXCEPTION_CONTINUE_SEARCH;
  }

  SYSTEMTIME time;
  GetSystemTime(&time);
  const auto* record = exception->ExceptionRecord;
  HMODULE module = nullptr;
  wchar_t module_path[MAX_PATH] = L"unknown";
  GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS |
                        GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT,
                    reinterpret_cast<LPCWSTR>(record->ExceptionAddress),
                    &module);
  if (module) GetModuleFileNameW(module, module_path, MAX_PATH);

  char line[2048] = {};
  StringCchPrintfA(
      line, ARRAYSIZE(line),
      "\r\n%04u-%02u-%02uT%02u:%02u:%02uZ Tidespeed %s pid=%lu tid=%lu "
      "exception=0x%08lX address=%p module=%ls offset=0x%llX\r\n",
      time.wYear, time.wMonth, time.wDay, time.wHour, time.wMinute,
      time.wSecond, FLUTTER_VERSION, GetCurrentProcessId(), GetCurrentThreadId(),
      record->ExceptionCode, record->ExceptionAddress, module_path,
      static_cast<unsigned long long>(
          reinterpret_cast<uintptr_t>(record->ExceptionAddress) -
          reinterpret_cast<uintptr_t>(module)));
  WriteLog(line);

  // No minidump is written on purpose: even a normal minidump carries
  // thread stacks and register contents, which can include cookie or
  // token strings. The log line (time, exception code, module, offset)
  // is enough to identify the faulting module.
  return EXCEPTION_CONTINUE_SEARCH;
}

void InstallCrashHandler() {
  // Match Dart's Windows storage path independently of the working directory.
  wchar_t executable[32768] = {};
  const DWORD length = GetModuleFileNameW(nullptr, executable, ARRAYSIZE(executable));
  if (length == 0 || length >= ARRAYSIZE(executable)) return;
  const auto directory = std::filesystem::path(executable).parent_path() /
                         L"storage" / L"logs";
  std::error_code error;
  std::filesystem::create_directories(directory, error);
  if (error) return;

  crash_log = CreateFileW((directory / L"native-crash.log").c_str(),
                         FILE_APPEND_DATA, FILE_SHARE_READ, nullptr, OPEN_ALWAYS,
                         FILE_ATTRIBUTE_NORMAL, nullptr);
  SetUnhandledExceptionFilter(UnhandledException);
  AddVectoredExceptionHandler(1, FatalCallbackException);
}
