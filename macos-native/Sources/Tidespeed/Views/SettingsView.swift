import AppKit
import SwiftUI

// 設定画面（Settings シーン用）。各セクションはガラスカード。
// Form の grouped スタイルはセクション背景を差し替えられないため、
// 見た目はフォームのまま、実体はガラスカードの積み重ねにしてある。
// App 側では Settings シーンにも .environmentObject(state) が必要。

struct SettingsView: View {
    @EnvironmentObject private var state: AppState

    @State private var downloadDir = ""
    @State private var maxRunning = 3
    @State private var autoStartTasks = true
    @State private var autoCategorize = false
    @State private var didSync = false

    var body: some View {
        ZStack {
            AmbientBackground()
            Color.clear.glassBackdrop()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if state.config == nil {
                        loadingCard
                    } else {
                        downloadSection
                        behaviorSection
                        organizeSection
                    }

                    if let lastError = state.lastError, !lastError.isEmpty {
                        errorCard(lastError)
                    }

                    Text("Tidespeed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
                .padding(20)
            }
        }
        .frame(width: 540)
        .frame(minHeight: 420)
        .task {
            await state.loadConfig()
            syncFromConfig()
        }
    }

    // MARK: - セクション

    private var downloadSection: some View {
        GlassSection("ダウンロード", systemImage: "arrow.down.circle") {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("保存先フォルダ")
                        .font(.callout.weight(.semibold))
                    HStack(spacing: 8) {
                        TextField("保存先フォルダ", text: $downloadDir)
                            .textFieldStyle(.plain)
                            .glassField()
                            .onSubmit { applyDownloadDir() }
                        Button {
                            chooseDirectory()
                        } label: {
                            Label("参照…", systemImage: "folder")
                        }
                        .glassButton()
                    }
                    Text("新しいタスクの保存先の初期値になります。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Divider()

                HStack(spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("同時ダウンロード数")
                            .font(.callout.weight(.semibold))
                        Text("同時に進めるタスクの上限です。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Stepper(value: maxRunningBinding, in: 1...20) {
                        Text("\(maxRunning) 件")
                            .font(.callout.monospacedDigit())
                            .frame(minWidth: 52, alignment: .trailing)
                    }
                }
            }
        }
    }

    private var behaviorSection: some View {
        GlassSection("動作", systemImage: "play.circle") {
            Toggle(isOn: autoStartBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("起動時にタスクを再開する")
                        .font(.callout.weight(.semibold))
                    Text("アプリを開いたとき、止まっていたタスクを自動で再開します。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
        }
    }

    private var organizeSection: some View {
        GlassSection("整理", systemImage: "folder") {
            Toggle(isOn: autoCategorizeBinding) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("自動カテゴリ分け")
                        .font(.callout.weight(.semibold))
                    Text("ファイルの種類ごとに保存先フォルダへ振り分けます。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .toggleStyle(.switch)
        }
    }

    private var loadingCard: some View {
        HStack(spacing: 12) {
            ProgressView()
                .controlSize(.small)
            Text("設定を読み込んでいます…")
                .font(.callout)
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 18)
    }

    private func errorCard(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
            Text(message)
                .font(.callout)
                .textSelection(.enabled)
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassCard(cornerRadius: 14, tint: Color.red.opacity(0.25))
    }

    // MARK: - バインディング（変更したら即コアへ反映）

    private var maxRunningBinding: Binding<Int> {
        Binding(
            get: { maxRunning },
            set: { newValue in
                maxRunning = newValue
                Task { await state.setMaxRunning(newValue) }
            }
        )
    }

    private var autoStartBinding: Binding<Bool> {
        Binding(
            get: { autoStartTasks },
            set: { newValue in
                autoStartTasks = newValue
                Task { await state.setAutoStartTasks(newValue) }
            }
        )
    }

    private var autoCategorizeBinding: Binding<Bool> {
        Binding(
            get: { autoCategorize },
            set: { newValue in
                autoCategorize = newValue
                Task { await state.setAutoCategorize(newValue) }
            }
        )
    }

    // MARK: - 読み込みと保存先

    private func syncFromConfig() {
        guard !didSync, let config = state.config else { return }
        downloadDir = config.downloadDir
        maxRunning = min(max(config.maxRunning, 1), 20)
        autoStartTasks = config.autoStartTasks
        autoCategorize = config.autoCategorize ?? false
        didSync = true
    }

    private func applyDownloadDir() {
        let dir = downloadDir.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !dir.isEmpty else { return }
        downloadDir = dir
        Task { await state.setDownloadDir(dir) }
    }

    private func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.canCreateDirectories = true
        panel.prompt = "選択"
        panel.message = "保存先フォルダを選んでください"
        let current = downloadDir.trimmingCharacters(in: .whitespacesAndNewlines)
        if !current.isEmpty {
            panel.directoryURL = URL(fileURLWithPath: current)
        }
        if panel.runModal() == .OK, let url = panel.url {
            downloadDir = url.path
            applyDownloadDir()
        }
    }
}
