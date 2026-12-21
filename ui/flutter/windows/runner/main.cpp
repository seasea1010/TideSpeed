#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>
#include <werapi.h>

#include <desktop_multi_window/desktop_multi_window_plugin.h>

#include "app_links/app_links_plugin_c_api.h"
#include "crash_handler.h"
#include "flutter_window.h"
#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

bool SendAppLinkToInstance(const std::wstring& title) {
  HWND hwnd = ::FindWindow(L"FLUTTER_RUNNER_WIN32_WINDOW", title.c_str());
  if (!hwnd) {
    return false;
  }

  SendAppLink(hwnd);

  WINDOWPLACEMENT place = {sizeof(WINDOWPLACEMENT)};
  GetWindowPlacement(hwnd, &place);
  switch (place.showCmd) {
    case SW_SHOWMAXIMIZED:
      ShowWindow(hwnd, SW_SHOWMAXIMIZED);
      break;
    case SW_SHOWMINIMIZED:
      ShowWindow(hwnd, SW_RESTORE);
      break;
    default:
      ShowWindow(hwnd, SW_NORMAL);
      break;
  }

  SetWindowPos(0, HWND_TOP, 0, 0, 0, 0,
               SWP_SHOWWINDOW | SWP_NOSIZE | SWP_NOMOVE);
  SetForegroundWindow(hwnd);
  return true;
}

bool IsMultiWindowLaunch(const std::vector<std::string>& arguments) {
  return !arguments.empty() && arguments.front() == "multi_window";
}

namespace {

// Reduces what a crash or a memory-disclosure bug can leak, without
// breaking plugins, WebView2 child processes, or portable installs:
//
// - WER exclusion + no fault dialog: Windows Error Reporting must not
//   write a crash dump containing process memory (cookies, tokens).
//   The app's own crash handler only writes a text log line.
// - Extension points disabled: no AppInit DLLs / legacy hooks.
// - No low-integrity image loads: DLLs from low-IL locations are
//   refused. Remote (UNC) images are deliberately still allowed so a
//   portable install on a network share keeps working.
// - Heap corruption terminates instead of continuing in a corrupted
//   state.
//
// Deliberately not enabled: dynamic-code prohibition and signature
// policy (unsigned plugin/Go DLLs and WebView2 would break), font
// disabling (the font feature), child-process prohibition (WebView2,
// native host, ffmpeg), Win32k syscall disabling (GUI), strict
// handle checks (turns plugin bugs into crashes), CET shadow stack
// and side-channel isolation (hardware/perf dependent, untested).
void ApplyProcessHardening() {
  SetErrorMode(SEM_FAILCRITICALERRORS | SEM_NOGPFAULTERRORBOX |
               SEM_NOOPENFILEERRORBOX);
  // Per-user WER exclusion for this executable; best-effort.
  WerAddExcludedApplication(L"tidespeed.exe", FALSE);
  HeapSetInformation(nullptr, HeapEnableTerminationOnCorruption, nullptr, 0);

  PROCESS_MITIGATION_EXTENSION_POINT_DISABLE_POLICY extension_points = {};
  extension_points.DisableExtensionPoints = TRUE;
  SetProcessMitigationPolicy(ProcessExtensionPointDisablePolicy,
                             &extension_points, sizeof(extension_points));

  PROCESS_MITIGATION_IMAGE_LOAD_POLICY image_load = {};
  image_load.NoLowMandatoryLabelImages = TRUE;
  SetProcessMitigationPolicy(ProcessImageLoadPolicy, &image_load,
                             sizeof(image_load));
}

}  // namespace

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  ApplyProcessHardening();
  InstallCrashHandler();
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  flutter::DartProject project(L"data");
  std::vector<std::string> command_line_arguments = GetCommandLineArguments();
  if (!IsMultiWindowLaunch(command_line_arguments) &&
      SendAppLinkToInstance(L"Tidespeed")) {
    return EXIT_SUCCESS;
  }

  DesktopMultiWindowSetWindowCreatedCallback([](void *controller) {
    auto *flutter_view_controller =
        reinterpret_cast<flutter::FlutterViewController *>(controller);
    RegisterPlugins(flutter_view_controller->engine());
  });

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project);
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 720);
  if (!window.Create(L"Tidespeed", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  BOOL message_result;
  while ((message_result = ::GetMessage(&msg, nullptr, 0, 0)) > 0) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return message_result == -1 ? EXIT_FAILURE : static_cast<int>(msg.wParam);
}
