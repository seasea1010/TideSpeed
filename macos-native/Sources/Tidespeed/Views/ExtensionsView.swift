import AppKit
import SwiftUI

// 拡張機能ページ。本家レールの「拡張機能」から開く。
// 一覧・Git URLからのインストール・有効/無効・削除・更新確認/更新・
// 設定編集・VirusTotalスキャンまで、エンジンAPIでできることは全部ここ。

struct ExtensionsPageView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme

    @State private var extensions: [[String: Any]] = []
    @State private var loading = true
    @State private var installURL = ""
    @State private var busy = false
    @State private var message: String?

    private var palette: TPalette {
        TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("拡張機能")
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(palette.textPrimary)
                Spacer()
                Button {
                    Task { await reload() }
                } label: {
                    Label("再読み込み", systemImage: "arrow.clockwise")
                }
                .glassButton()
            }
            .padding(.horizontal, 32)
            .frame(height: TLayout.contentHeaderHeight)
            .padding(.top, TLayout.glassFloatingInset)

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    installCard

                    if let message {
                        Text(message)
                            .font(.callout)
                            .foregroundStyle(palette.textSecondary)
                            .textSelection(.enabled)
                    }

                    if loading {
                        HStack(spacing: 12) {
                            ProgressView().controlSize(.small)
                            Text("読み込んでいます…")
                                .foregroundStyle(palette.textSecondary)
                        }
                    } else if extensions.isEmpty {
                        VStack(spacing: 18) {
                            Image(systemName: "puzzlepiece.extension")
                                .font(.system(size: 48, weight: .light))
                                .foregroundStyle(palette.textMuted)
                            Text("拡張機能はまだありません")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundStyle(palette.textPrimary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 48)
                    } else {
                        ForEach(Array(extensions.enumerated()), id: \.offset) { _, ext in
                            ExtensionCard(state: state, palette: palette, ext: ext) {
                                Task { await reload() }
                            }
                        }
                    }
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 16)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task { await reload() }
    }

    private var installCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Gitリポジトリからインストール")
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(palette.textPrimary)
            HStack(spacing: 8) {
                TextField("https://github.com/…", text: $installURL)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .glassField()
                    .onSubmit { install() }
                Button(busy ? "インストール中…" : "インストール") {
                    install()
                }
                .glassButton(prominent: true)
                .disabled(busy || installURL.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Text("インストール前に、拡張機能が要求する権限と作者を確認してください。拡張機能はダウンロード処理に介入できます。")
                .font(.system(size: 12))
                .foregroundStyle(palette.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .glassCard(cornerRadius: 14)
    }

    private func reload() async {
        loading = true
        do {
            extensions = try await state.fetchExtensions()
            message = nil
        } catch {
            message = "拡張機能を読み込めませんでした: \(error.localizedDescription)"
        }
        loading = false
    }

    private func install() {
        let url = installURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !url.isEmpty else { return }
        busy = true
        Task {
            do {
                try await state.installExtension(url: url)
                installURL = ""
                message = "インストールしました"
                await reload()
            } catch {
                message = "インストールできませんでした: \(error.localizedDescription)"
            }
            busy = false
        }
    }
}

struct ExtensionCard: View {
    @ObservedObject var state: AppState
    let palette: TPalette
    let ext: [String: Any]
    let onChanged: () -> Void

    @State private var busy = false
    @State private var detail: String?
    @State private var showSettings = false
    @State private var settingValues: [String: String] = [:]

    private var identity: String { ext["identity"] as? String ?? "" }
    private var title: String {
        let title = ext["title"] as? String ?? ""
        return title.isEmpty ? (ext["name"] as? String ?? identity) : title
    }
    private var disabled: Bool { ext["disabled"] as? Bool ?? false }
    private var settings: [[String: Any]] { ext["settings"] as? [[String: Any]] ?? [] }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "puzzlepiece.extension")
                    .font(.system(size: 18))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 36, height: 36)
                    .background(palette.taskCardIconBg,
                                in: RoundedRectangle(cornerRadius: TLayout.controlRadius))
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                        Text(ext["version"] as? String ?? "")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(palette.textMuted)
                    }
                    Text(ext["description"] as? String ?? "")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textSecondary)
                        .lineLimit(2)
                    Text("作者: \(ext["author"] as? String ?? "")")
                        .font(.system(size: 12))
                        .foregroundStyle(palette.textMuted)
                }
                Spacer(minLength: 0)
                Toggle("", isOn: Binding(
                    get: { !disabled },
                    set: { enabled in
                        run { try await state.switchExtension(identity: identity, enabled: enabled) }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
                .help(disabled ? "有効にする" : "無効にする")
            }

            HStack(spacing: 8) {
                if !settings.isEmpty {
                    Button(showSettings ? "設定を閉じる" : "設定") {
                        showSettings.toggle()
                        syncSettingValues()
                    }
                    .glassButton()
                }
                Button("更新を確認") {
                    run {
                        let result = try await state.checkExtensionUpdate(identity: identity)
                        let hasUpdate = result["hasUpdate"] as? Bool ?? false
                        let version = result["version"] as? String ?? ""
                        detail = hasUpdate ? "新しいバージョンがあります: \(version)" : "最新です"
                    }
                }
                .glassButton()
                Button("更新") {
                    run { try await state.updateExtension(identity: identity) }
                }
                .glassButton()
                Button("VirusTotalでスキャン") {
                    run {
                        let result = try await state.scanExtensionVirusTotal(identity: identity, upload: false)
                        detail = VirusTotalSummary.text(from: result)
                    }
                }
                .glassButton()
                if let homepage = ext["homepage"] as? String, !homepage.isEmpty,
                   let url = URL(string: homepage) {
                    Button("ホームページ") {
                        NSWorkspace.shared.open(url)
                    }
                    .glassButton()
                }
                Spacer(minLength: 0)
                Button(role: .destructive) {
                    run { try await state.deleteExtension(identity: identity) }
                } label: {
                    Label("削除", systemImage: "trash")
                        .foregroundStyle(palette.error)
                }
                .glassButton()
            }
            .font(.system(size: 13))
            .disabled(busy)

            if showSettings {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(settings.enumerated()), id: \.offset) { _, setting in
                        let name = setting["name"] as? String ?? ""
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(setting["title"] as? String ?? name)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(palette.textPrimary)
                                if let description = setting["description"] as? String, !description.isEmpty {
                                    Text(description)
                                        .font(.system(size: 12))
                                        .foregroundStyle(palette.textSecondary)
                                }
                            }
                            Spacer(minLength: 0)
                            TextField("", text: Binding(
                                get: { settingValues[name] ?? "" },
                                set: { settingValues[name] = $0 }
                            ))
                            .textFieldStyle(.plain)
                            .frame(width: 260)
                            .glassField()
                        }
                    }
                    HStack {
                        Spacer()
                        Button("設定を保存") {
                            saveSettings()
                        }
                        .glassButton(prominent: true)
                    }
                }
                .padding(.top, 4)
            }

            if let detail {
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundStyle(palette.textSecondary)
                    .textSelection(.enabled)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassCard(cornerRadius: 14, interactive: true)
    }

    private func syncSettingValues() {
        for setting in settings {
            guard let name = setting["name"] as? String else { continue }
            if let value = setting["value"] {
                settingValues[name] = "\(value)"
            }
        }
    }

    private func saveSettings() {
        var payload: [String: Any] = [:]
        for setting in settings {
            guard let name = setting["name"] as? String else { continue }
            let raw = settingValues[name] ?? ""
            let type = setting["type"] as? String ?? "string"
            switch type {
            case "bool", "boolean":
                payload[name] = ["true", "1", "yes"].contains(raw.lowercased())
            case "number", "int", "integer":
                payload[name] = Int(raw) ?? 0
            case "float", "double":
                payload[name] = Double(raw) ?? 0
            default:
                payload[name] = raw
            }
        }
        run { try await state.updateExtensionSettings(identity: identity, settings: payload) }
    }

    private func run(_ action: @escaping () async throws -> Void) {
        busy = true
        Task {
            do {
                try await action()
                onChanged()
            } catch {
                detail = error.localizedDescription
            }
            busy = false
        }
    }
}

enum VirusTotalSummary {
    static func text(from report: [String: Any]) -> String {
        // 拡張スキャンは {report: {...}} の形のことがある
        let body = (report["report"] as? [String: Any]) ?? report
        let found = body["found"] as? Bool ?? false
        if !found {
            return "VirusTotal: このファイルは登録されていません"
        }
        let malicious = (body["malicious"] as? NSNumber)?.intValue ?? 0
        let suspicious = (body["suspicious"] as? NSNumber)?.intValue ?? 0
        let total = (body["total"] as? NSNumber)?.intValue ?? 0
        let detected = malicious + suspicious
        if detected == 0 {
            return "VirusTotal: \(total)エンジン中、検出はありませんでした"
        }
        return "VirusTotal: \(total)エンジン中\(detected)件が検出しました"
    }
}
