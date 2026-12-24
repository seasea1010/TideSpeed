import AppKit
import SwiftUI

// タスク1件分の行。本家デスクトップ版 TaskCardDesktop の再現:
//   高さ72、左右17、左に32pxのアイコン箱、名前15px、
//   進捗バー、メタ行（ダウンロード済み/合計・%・速度・残り時間・状態）、
//   右端にアイコンだけの操作（状態で変わる）。
// 素材はガラス。完了行は進捗バーの代わりに完了メタ行だけ。

struct TaskRowView: View {
    @ObservedObject var state: AppState
    let task: DownloadTask
    let palette: TPalette
    var batchMode: Bool = false
    var selectedInBatch: Bool = false
    var onToggleBatch: () -> Void = {}
    var onTap: () -> Void = {}

    @State private var showDeleteConfirm = false
    @State private var copied = false

    var body: some View {
        HStack(spacing: 16) {
            if batchMode {
                Button(action: onToggleBatch) {
                    Image(systemName: selectedInBatch ? "checkmark.square.fill" : "square")
                        .font(.system(size: 18))
                        .foregroundStyle(selectedInBatch ? palette.brand : palette.textMuted)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
            }

            // 本家 TaskCardIcon: 32px、角丸8、taskCardIconBg の箱
            Image(systemName: fileIconName)
                .font(.system(size: 16))
                .foregroundStyle(task.status == .error ? palette.error : palette.textSecondary)
                .frame(width: 36, height: 36)
                // 行自体がガラス面なので、上の小物は塗りで示す
                // （公式: ガラスの上にガラスを重ねない）。
                .background(palette.surfaceSoft.opacity(0.55),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Text(task.displayName)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    Spacer(minLength: 0)
                    actionButtons
                }
                .frame(minHeight: 28)

                if task.status == .done {
                    completedMeta
                        .padding(.top, 6)
                        .padding(.bottom, 10)
                } else {
                    progressBar
                        .padding(.top, 6)
                    metaLine
                        .padding(.top, 4)
                        .padding(.bottom, 10)
                }
            }
        }
        .padding(.horizontal, 17)
        .frame(minHeight: TLayout.taskRowHeight)
        .glassCard(cornerRadius: TLayout.controlRadius, interactive: true)
        .contentShape(Rectangle())
        .gesture(
            TapGesture(count: 2).onEnded {
                if task.status == .done {
                    openFile()
                }
            }
            .exclusively(before: TapGesture().onEnded {
                if batchMode {
                    onToggleBatch()
                } else {
                    onTap()
                }
            })
        )
        .contextMenu { contextMenuItems }
        .confirmationDialog(
            "このタスクを削除しますか？",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("タスクを削除", role: .destructive) {
                Task { await state.delete(id: task.id, force: false) }
            }
            Button("ファイルも一緒に削除", role: .destructive) {
                Task { await state.delete(id: task.id, force: true) }
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text(task.displayName)
        }
    }

    // MARK: - 操作（本家と同じ組み合わせ）

    @ViewBuilder
    private var actionButtons: some View {
        HStack(spacing: 6) {
            switch task.status {
            case .running, .ready, .wait:
                iconButton(systemImage: "pause", help: "一時停止") {
                    Task { await state.pause(id: task.id) }
                }
                iconButton(systemImage: "xmark", help: "削除") {
                    showDeleteConfirm = true
                }
            case .pause:
                iconButton(systemImage: "play.fill", help: "再開") {
                    Task { await state.resume(id: task.id) }
                }
                iconButton(systemImage: "xmark", help: "削除") {
                    showDeleteConfirm = true
                }
            case .error:
                iconButton(systemImage: "arrow.clockwise", help: "再試行") {
                    Task { await state.resume(id: task.id) }
                }
                iconButton(systemImage: "trash", help: "削除") {
                    showDeleteConfirm = true
                }
            case .done:
                iconButton(systemImage: "folder", help: "Finderで表示") {
                    revealInFinder()
                }
                iconButton(systemImage: "trash", help: "削除") {
                    showDeleteConfirm = true
                }
            }
        }
    }

    private func iconButton(systemImage: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 14))
                .foregroundStyle(palette.textSecondary)
                .frame(width: 32, height: 32)
                .background(palette.surfaceSoft.opacity(0.45), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
.accessibilityLabel(help)
    }

    // MARK: - 進捗とメタ

    private var progressBar: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(palette.progressTrack)
                Capsule()
                    .fill(task.status == .error ? palette.error : palette.brand)
                    .frame(width: geometry.size.width * min(max(task.fraction, 0), 1))
            }
        }
        .frame(height: 4)
    }

    private var metaLine: some View {
        HStack(spacing: 16) {
            Text(sizeText)
            if task.totalSize > 0 {
                Text("\(Int((task.fraction * 100).rounded()))%")
            }
            if task.status == .running {
                Text(Format.speed(task.progress.speed))
                if task.progress.uploadSpeed > 0 {
                    Text("↑ \(Format.speed(task.progress.uploadSpeed))")
                }
                Text(remainingText)
            } else if task.status == .pause {
                Text("一時停止中")
            } else if task.status == .error {
                Text(errorText)
                    .foregroundStyle(palette.error)
                    .lineLimit(1)
                    .truncationMode(.middle)
            } else {
                Text(task.status.label)
            }
            Spacer(minLength: 0)
        }
        .font(.system(size: 12).monospacedDigit())
        .foregroundStyle(palette.taskMeta)
        .lineLimit(1)
    }

    private var completedMeta: some View {
        HStack(spacing: 16) {
            Text(task.totalSize > 0 ? Format.bytes(task.totalSize) : Format.bytes(task.progress.downloaded))
            if task.progress.uploadSpeed > 0 {
                Text("↑ \(Format.speed(task.progress.uploadSpeed))")
            }
            Text("完了")
            Spacer(minLength: 0)
        }
        .font(.system(size: 12).monospacedDigit())
        .foregroundStyle(palette.taskMeta)
        .lineLimit(1)
    }

    private var sizeText: String {
        if task.totalSize > 0 {
            return "\(Format.bytes(task.progress.downloaded)) / \(Format.bytes(task.totalSize))"
        }
        return task.progress.downloaded == 0 ? "サイズ不明" : Format.bytes(task.progress.downloaded)
    }

    private var remainingText: String {
        guard task.totalSize > task.progress.downloaded, task.progress.speed > 0 else {
            return "ダウンロード中"
        }
        return Format.eta(remaining: task.totalSize - task.progress.downloaded,
                          speed: task.progress.speed)
    }

    private var errorText: String {
        if let error = task.error {
            return error.detail.isEmpty ? error.code : error.detail
        }
        return "失敗"
    }

    private var fileIconName: String {
        let ext = (task.displayName as NSString).pathExtension.lowercased()
        switch ext {
        case "zip", "rar", "7z", "tar", "gz", "xz", "bz2", "dmg", "iso", "pkg":
            return "archivebox"
        case "png", "jpg", "jpeg", "gif", "webp", "heic", "bmp", "svg":
            return "photo"
        case "mp4", "mov", "mkv", "avi", "webm", "m4v":
            return "film"
        case "mp3", "m4a", "flac", "wav", "aac", "ogg":
            return "music.note"
        case "pdf":
            return "doc.richtext"
        case "app", "exe", "msi":
            return "app"
        default:
            if ext == "torrent" {
                return "link"
            }
            return "doc"
        }
    }

    // MARK: - コンテキストメニュー

    @ViewBuilder
    private var contextMenuItems: some View {
        if task.canPause {
            Button("一時停止") {
                Task { await state.pause(id: task.id) }
            }
        }
        if task.canResume {
            Button(task.status == .error ? "再試行" : "再開") {
                Task { await state.resume(id: task.id) }
            }
        }
        Divider()
        Button("開く") {
            openFile()
        }
        Button("Finderで表示") {
            revealInFinder()
        }
        Button(copied ? "コピーしました" : "パスをコピー") {
            copyPath()
        }
        Divider()
        Button("削除…", role: .destructive) {
            showDeleteConfirm = true
        }
    }

    private func openFile() {
        let url = URL(fileURLWithPath: task.filePath)
        if FileManager.default.fileExists(atPath: task.filePath) {
            NSWorkspace.shared.open(url)
        } else {
            revealInFinder()
        }
    }

    private func revealInFinder() {
        let url = URL(fileURLWithPath: task.filePath)
        if FileManager.default.fileExists(atPath: task.filePath) {
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } else {
            NSWorkspace.shared.open(url.deletingLastPathComponent())
        }
    }

    private func copyPath() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(task.filePath, forType: .string)
        copied = true
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            copied = false
        }
    }
}
