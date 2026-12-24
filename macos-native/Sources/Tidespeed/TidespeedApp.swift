import AppKit
import SwiftUI

@main
struct TidespeedApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var state = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(state)
                .frame(minWidth: 880, minHeight: 560)
                .onAppear {
                    appDelegate.state = state
                    state.bootstrap()
                }
                .onOpenURL { url in
                    state.pendingCreateURL = Self.downloadURL(from: url)
                }
        }
        .windowToolbarStyle(.unified)
        .commands {
            // Settings シーン任せだと ⌘, が効かない環境があったため、
            // アプリメニューの「設定…」を明示的に置き換えて保証する。
            CommandGroup(replacing: .appSettings) {
                Button("設定…", systemImage: "gearshape") {
                    NSApplication.shared.sendAction(
                        Selector(("showSettingsWindow:")), to: nil, from: nil
                    )
                }
                .keyboardShortcut(",", modifiers: .command)
            }
            CommandGroup(replacing: .newItem) {
                Button("タスクを作成…", systemImage: "plus") {
                    state.pendingCreateURL = ""
                }
                .keyboardShortcut("n", modifiers: .command)
            }
            CommandMenu("タスク") {
                Button("すべて一時停止", systemImage: "pause") {
                    Task { await state.pauseAll() }
                }
                Button("すべて再開", systemImage: "play") {
                    Task { await state.resumeAll() }
                }
                Divider()
                Button("再読み込み", systemImage: "arrow.clockwise") {
                    Task { await state.refresh() }
                }
                .keyboardShortcut("r", modifiers: .command)
            }
        }

        Settings {
            SettingsView()
                .environmentObject(state)
        }
    }

    /// tidespeed://<url> deep links and .torrent files both land here.
    private static func downloadURL(from url: URL) -> String {
        if url.scheme == "tidespeed" {
            let rest = String(url.absoluteString.dropFirst("tidespeed://".count))
            return rest.removingPercentEncoding ?? rest
        }
        return url.absoluteString
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    weak var state: AppState?

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        // Bounded drain inside the core (3s), safe to call synchronously.
        GopeedCore.shared.stop()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let url = urls.first else { return }
        Task { @MainActor in
            state?.pendingCreateURL = url.isFileURL ? url.path : url.absoluteString
        }
    }
}
