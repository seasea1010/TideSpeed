import AppKit
import SwiftUI

// メイン画面。本家（Flutter版）のデスクトップ構成をそのまま再現する:
//   左端に幅78のレール（アプリアイコン／タスク／設定）、
//   その隣に幅216のフィルタペイン（見出し「タスク」＋
//   ダウンロード中／完了／失敗＋件数、下部に速度モニター）、
//   右がコンテンツ（検索＋タスクを作成＋一時停止/再開/削除/一括選択の
//   トップバー、スマートフォルダー/タグのチップ列、タスク一覧）。
// 素材だけ全部 Liquid Glass（浮遊するガラス板）に置き換えてある。
// レールは本家（タスク／ブラウザ／拡張機能／設定）に、せあの指示で
// 「接続テスト」（Fast.com）を追加してある。

enum SidebarFilter: String, CaseIterable, Identifiable {
    case downloading
    case completed
    case failed

    var id: String { rawValue }

    var title: String {
        switch self {
        case .downloading: return "ダウンロード中"
        case .completed: return "完了"
        case .failed: return "失敗"
        }
    }

    /// 本家アイコン: south_rounded / check_circle_outline / error_outline
    var systemImage: String {
        switch self {
        case .downloading: return "arrow.down"
        case .completed: return "checkmark.circle"
        case .failed: return "exclamationmark.circle"
        }
    }

    func matches(_ task: DownloadTask) -> Bool {
        switch self {
        case .downloading:
            // 本家と同じく一時停止中も「ダウンロード中」に入る
            return task.status == .running || task.status == .pause
                || task.status == .ready || task.status == .wait
        case .completed:
            return task.status == .done
        case .failed:
            return task.status == .error
        }
    }
}

/// 本家のスマートフォルダー（builtinSmartFolders）。
enum SmartFolder: String, CaseIterable, Identifiable {
    case large
    case archives
    case untagged

    var id: String { rawValue }

    var title: String {
        switch self {
        case .large: return "1GB以上"
        case .archives: return "zipアーカイブ"
        case .untagged: return "タグなし"
        }
    }

    func matches(_ task: DownloadTask) -> Bool {
        switch self {
        case .large:
            return task.totalSize >= 1024 * 1024 * 1024
        case .archives:
            return (task.displayName as NSString).pathExtension.lowercased() == "zip"
        case .untagged:
            return task.tags.isEmpty
        }
    }
}

enum RailSection {
    case tasks
    case browser
    case extensions
    case siteDownload
    case speedTest
    case settings
}

struct ContentView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var section: RailSection = .tasks
    @State private var filter: SidebarFilter = .downloading
    @State private var searchText = ""
    @State private var showCreateTask = false
    @State private var selectedTag: String?
    @State private var selectedFolder: SmartFolder?
    @State private var batchMode = false
    @State private var batchSelection: Set<String> = []
    @State private var showDeleteSelectedConfirm = false
    @State private var showStats = false
    @State private var clipboardWatch = false
    @State private var clipboardCandidate: String?
    @State private var lastPasteboardChange = NSPasteboard.general.changeCount
    @State private var detailTask: DownloadTask?

    private var palette: TPalette {
        TPalette(dark: colorScheme == .dark, themeColorKey: state.themeColorKey)
    }

    private var filteredTasks: [DownloadTask] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return state.tasks.filter { task in
            guard filter.matches(task) else { return false }
            if !query.isEmpty, !task.displayName.lowercased().contains(query) { return false }
            if let selectedTag, !task.tags.contains(selectedTag) { return false }
            if let selectedFolder, !selectedFolder.matches(task) { return false }
            return true
        }
    }

    private var allTags: [String] {
        Array(Set(state.tasks.flatMap { $0.tags })).sorted()
    }

    private var selectedTasks: [DownloadTask] {
        state.tasks.filter { batchSelection.contains($0.id) }
    }

    private var canPauseSelected: Bool { selectedTasks.contains { $0.canPause } }
    private var canResumeSelected: Bool { selectedTasks.contains { $0.canResume } }

    var body: some View {
        ZStack {
            AmbientBackground()

            HStack(spacing: 0) {
                primaryRail
                switch section {
                case .tasks:
                    filterPane
                    tasksContent
                case .browser:
                    BrowserPageView()
                case .extensions:
                    ExtensionsPageView()
                case .siteDownload:
                    SiteDownloadPageView()
                case .speedTest:
                    SpeedTestPageView()
                case .settings:
                    SettingsPageView()
                }
            }
        }
        .frame(minWidth: 980, minHeight: 600)
        .tint(palette.brand)
        .preferredColorScheme(preferredScheme)
        .sheet(isPresented: $showCreateTask) {
            CreateTaskView(state: state, initialURL: state.pendingCreateURL ?? "")
        }
        .onChange(of: state.pendingCreateURL) { pending in
            if pending != nil {
                section = .tasks
                showCreateTask = true
            }
        }
        .onChange(of: showCreateTask) { showing in
            if !showing {
                state.pendingCreateURL = nil
            }
        }
        .sheet(isPresented: $showStats) {
            StatsView(state: state, palette: palette)
        }
        .sheet(item: $detailTask) { task in
            TaskDetailView(state: state, task: task, palette: palette)
        }
        .task(id: clipboardWatch) {
            guard clipboardWatch else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                let pasteboard = NSPasteboard.general
                if pasteboard.changeCount != lastPasteboardChange {
                    lastPasteboardChange = pasteboard.changeCount
                    if let text = pasteboard.string(forType: .string)?
                        .trimmingCharacters(in: .whitespacesAndNewlines),
                       text.hasPrefix("http://") || text.hasPrefix("https://")
                        || text.hasPrefix("magnet:") {
                        clipboardCandidate = text
                    }
                }
            }
        }
        .alert("クリップボードのURL", isPresented: Binding(
            get: { clipboardCandidate != nil },
            set: { if !$0 { clipboardCandidate = nil } }
        )) {
            Button("タスクを作成") {
                if let url = clipboardCandidate {
                    state.pendingCreateURL = url
                }
                clipboardCandidate = nil
            }
            Button("キャンセル", role: .cancel) {
                clipboardCandidate = nil
            }
        } message: {
            Text(clipboardCandidate ?? "")
        }
        .confirmationDialog(
            "選択したタスクを削除しますか？",
            isPresented: $showDeleteSelectedConfirm,
            titleVisibility: .visible
        ) {
            Button("タスクを削除", role: .destructive) {
                deleteSelected(force: false)
            }
            Button("ファイルも一緒に削除", role: .destructive) {
                deleteSelected(force: true)
            }
            Button("キャンセル", role: .cancel) {}
        } message: {
            Text("\(batchSelection.count) 件のタスクが対象です")
        }
    }

    private var preferredScheme: ColorScheme? {
        switch state.themeModeKey {
        case "dark": return .dark
        case "light": return .light
        default: return nil
        }
    }

    // MARK: - レール（本家 PrimaryRail、幅78）

    private var primaryRail: some View {
        VStack(spacing: 0) {
            Button {
                section = .tasks
            } label: {
                Image(nsImage: NSApplication.shared.applicationIconImage)
                    .resizable()
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.plain)
            .help("タスク")
.accessibilityLabel("タスク")
            .frame(height: TLayout.contentHeaderHeight)

            Spacer().frame(height: 8)

            railItem(systemImage: "arrow.down.circle", label: "タスク",
                     active: section == .tasks) {
                section = .tasks
            }

            Spacer().frame(height: 28)

            railItem(systemImage: "globe", label: "ブラウザ",
                     active: section == .browser) {
                section = .browser
            }

            Spacer().frame(height: 28)

            railItem(systemImage: "puzzlepiece.extension", label: "拡張機能",
                     active: section == .extensions) {
                section = .extensions
            }

            Spacer().frame(height: 28)

            railItem(systemImage: "arrow.down.doc", label: "サイトダウンロード",
                     active: section == .siteDownload) {
                section = .siteDownload
            }

            Spacer().frame(height: 28)

            railItem(systemImage: "gauge.with.dots.needle.67percent", label: "接続テスト",
                     active: section == .speedTest) {
                section = .speedTest
            }

            Spacer().frame(height: 28)

            railItem(systemImage: "gearshape", label: "設定",
                     active: section == .settings) {
                section = .settings
            }

            Spacer()
        }
        .frame(width: TLayout.railWidth)
        .frame(maxHeight: .infinity)
        .glassCard(cornerRadius: TLayout.glassRadius)
        .padding(.leading, TLayout.glassFloatingInset)
        .padding(.trailing, 4)
        .padding(.vertical, TLayout.glassFloatingInset)
    }

    private func railItem(
        systemImage: String,
        label: String,
        active: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            // 選択はガラスカプセルだけで示す。左端の緑バーは
            // カプセルの縁から切れ端が見えるので置かない。
            VStack(spacing: 3) {
                Image(systemName: systemImage)
                    .font(.system(size: 18))
                    .frame(width: 40, height: 24)
                // レール幅78の中に必ず収める。幅を明示しないと
                // Textが理想幅ではみ出して左右が切れる。
                Text(label)
                    .font(.system(size: 10, weight: active ? .bold : .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .truncationMode(.tail)
                    .multilineTextAlignment(.center)
                    .frame(width: TLayout.railWidth - 8)
            }
            .foregroundStyle(active ? palette.brand : palette.textMuted)
            .padding(.vertical, 7)
            .frame(width: TLayout.railWidth - 12)
            .glassSelection(active: active, tint: palette.brand)
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: active)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
.accessibilityLabel(label)
    }

    // MARK: - フィルタペイン（本家 SecondaryNavigationPane、幅216）

    private var filterPane: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("タスク")
                .font(.system(size: 12, weight: .bold))
                .kerning(2.4)
                .foregroundStyle(palette.textMuted)
                .padding(.horizontal, 16)
                .frame(height: TLayout.contentHeaderHeight, alignment: .leading)

            Spacer().frame(height: 8)

            VStack(spacing: 4) {
                ForEach(SidebarFilter.allCases) { item in
                    filterItem(item)
                }
            }
            .padding(.horizontal, 12)

            Spacer()

            speedMonitor
                .padding(.horizontal, 8)
                .padding(.bottom, 24)
        }
        .frame(width: TLayout.filterSidebarWidth)
        .frame(maxHeight: .infinity)
        .glassCard(cornerRadius: TLayout.glassRadius)
        .padding(.leading, 4)
        .padding(.trailing, TLayout.glassFloatingInset)
        .padding(.vertical, TLayout.glassFloatingInset)
    }

    private func filterItem(_ item: SidebarFilter) -> some View {
        let active = filter == item
        let count = state.tasks.filter { item.matches($0) }.count
        return Button {
            filter = item
            batchSelection = []
        } label: {
            HStack(spacing: 10) {
                Image(systemName: item.systemImage)
                    .font(.system(size: 15))
                    .frame(width: 18)
                // 「ダウンロード中」を幅216の中で省略なしで収める。
                Text(item.title)
                    .font(.system(size: 14, weight: .medium))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                Spacer(minLength: 4)
                Text("\(count)")
                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    // ガラス面（フィルタペイン）の上の小物は、ガラスを重ねず
                    // 塗りと透明度で示す（WWDC25: glass on glass を避ける）。
                    .background(palette.surfaceSoft.opacity(0.55), in: Capsule())
            }
            .foregroundStyle(active ? palette.brand : palette.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSelection(active: active, tint: palette.brand)
            .animation(reduceMotion ? nil : .spring(response: 0.35, dampingFraction: 0.8), value: active)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// 本家 SpeedMonitorCard: 左に半円ゲージ、右に下り/上りの速度。
    private var speedMonitor: some View {
        HStack(spacing: 14) {
            SpeedGauge(fraction: gaugeFraction, palette: palette)
                .frame(width: 60, height: 32)
            VStack(alignment: .trailing, spacing: 4) {
                speedLine(systemImage: "arrow.down", bytesPerSecond: state.totalSpeed,
                          color: palette.textPrimary, size: 13)
                speedLine(systemImage: "arrow.up", bytesPerSecond: state.totalUploadSpeed,
                          color: palette.textSecondary, size: 11)
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 12)
        // フィルタペイン自体がガラス面なので、速度モニターは塗りで示す。
        .background(palette.surfaceSoft.opacity(0.45),
                    in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .animation(.easeInOut(duration: 0.3), value: state.totalSpeed)
        .animation(.easeInOut(duration: 0.3), value: state.totalUploadSpeed)
    }

    private var gaugeFraction: Double {
        let mbps = Double(state.totalSpeed) / (1024 * 1024)
        guard mbps > 0 else { return 0 }
        return min(1, mbps / (mbps + 12))
    }

    private func speedLine(systemImage: String, bytesPerSecond: Int64, color: Color, size: CGFloat) -> some View {
        let parts = Format.speedParts(bytesPerSecond)
        return HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.system(size: 10, weight: .bold))
            Text(parts.value)
                .font(.system(size: size, weight: .bold).monospacedDigit())
                .contentTransition(.numericText())
            Text(parts.unit)
                .font(.system(size: 9, weight: .semibold))
                .kerning(1.2)
                .foregroundStyle(palette.textMuted)
        }
        .foregroundStyle(color)
    }

    // MARK: - コンテンツ

    @ViewBuilder
    private var tasksContent: some View {
        // カスタムバーは safeAreaBar で登録し、タスク一覧が
        // バーの下をスクロールしてスクロールエッジが効く形にする
        // （公式ドキュメント: カスタムバーはスクロールエッジに登録する）。
        if #available(macOS 26.0, *) {
            tasksListArea
                .safeAreaBar(edge: .top, spacing: 0) {
                    VStack(spacing: 0) {
                        topBar
                        libraryBar
                        if batchMode {
                            batchRow
                        }
                    }
                }
        } else {
            VStack(spacing: 0) {
                topBar
                libraryBar
                if batchMode {
                    batchRow
                }
                tasksListArea
            }
        }
    }

    private var tasksListArea: some View {
            ZStack {
                if let startupError = state.startupError {
                    startupErrorState(startupError)
                } else if !state.isReady {
                    ProgressView()
                        .controlSize(.large)
                } else if filteredTasks.isEmpty {
                    emptyState
                } else {
                    taskList
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .bottom) {
            if let lastError = state.lastError, !lastError.isEmpty {
                errorBanner(lastError)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 16)
            }
        }
    }

    /// 本家 TasksTopBar: 左に検索（最大240）、「タスクを作成」、
    /// 右に一時停止／再開／削除／一括選択のアイコンボタン。
    private var topBar: some View {
        HStack(spacing: 16) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.searchHint)
                TextField("ダウンロードを検索…", text: $searchText)
                    .accessibilityLabel("ダウンロードを検索")
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))
                    .foregroundStyle(palette.textPrimary)
            }
            .padding(.horizontal, 14)
            .frame(width: 240, height: 44)
            .glassPill(interactive: true)

            Spacer(minLength: 0)

            Button {
                showCreateTask = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus")
                    Text("タスクを作成")
                        .lineLimit(1)
                }
                .frame(minWidth: 104)
            }
            .buttonStyle(PrimaryActionButtonStyle(palette: palette))
            .disabled(!state.isReady)
            .keyboardShortcut("n", modifiers: .command)
            .help("タスクを作成（⌘N）")
.accessibilityLabel("タスクを作成（⌘N）")

            // 近接するガラス円盤は GlassEffectContainer でまとめて描画させる
            // （公式: 複数ガラスはコンテナに入れると性能と融合が正しくなる）。
            GlassGroup(spacing: 4) {
            HStack(spacing: 4) {
                topBarIconButton(systemImage: "pause", help: "一時停止",
                                 disabled: batchMode && !canPauseSelected) {
                    pauseAction()
                }
                topBarIconButton(systemImage: "play", help: "再開",
                                 disabled: batchMode && !canResumeSelected) {
                    resumeAction()
                }
                topBarIconButton(systemImage: "trash", help: "削除",
                                 disabled: batchSelection.isEmpty) {
                    showDeleteSelectedConfirm = true
                }
                topBarIconButton(systemImage: "checklist", help: "一括選択",
                                 disabled: false) {
                    toggleBatchMode()
                }
            }
            }
        }
        .padding(.horizontal, 32)
        .frame(height: TLayout.contentHeaderHeight)
        .padding(.top, TLayout.glassFloatingInset)
    }

    private func topBarIconButton(
        systemImage: String,
        help: String,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15))
                .foregroundStyle(disabled ? palette.textMuted.opacity(0.5) : palette.textSecondary)
                .frame(width: 38, height: 38)
                .glassDisc(interactive: true)
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(help)
.accessibilityLabel(help)
    }

    /// 本家 LibraryBar: スマートフォルダー＋タグのチップ列、
    /// 右端にクリップボード監視と統計。
    private var libraryBar: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
            GlassGroup(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(SmartFolder.allCases) { folder in
                    let count = state.tasks.filter { folder.matches($0) }.count
                    filterChip(label: "\(folder.title) (\(count))",
                               systemImage: "folder",
                               selected: selectedFolder == folder) {
                        selectedFolder = selectedFolder == folder ? nil : folder
                    }
                }
                ForEach(allTags, id: \.self) { tag in
                    filterChip(label: tag, systemImage: "tag",
                               selected: selectedTag == tag) {
                        selectedTag = selectedTag == tag ? nil : tag
                    }
                }
            }
            .padding(.leading, 32)
            .padding(.vertical, 4)
            }
            }
            Button {
                clipboardWatch.toggle()
            } label: {
                Image(systemName: clipboardWatch ? "doc.on.clipboard.fill" : "doc.on.clipboard")
                    .font(.system(size: 16))
                    .foregroundStyle(clipboardWatch ? palette.brand : palette.textSecondary)
                    .frame(width: 38, height: 38)
                    .glassDisc(interactive: true)
            }
            .buttonStyle(.plain)
            .help("クリップボード監視")
.accessibilityLabel("クリップボード監視")
            Button {
                showStats = true
            } label: {
                Image(systemName: "chart.bar")
                    .font(.system(size: 16))
                    .foregroundStyle(palette.textSecondary)
                    .frame(width: 38, height: 38)
                    .glassDisc(interactive: true)
            }
            .buttonStyle(.plain)
            .help("ダウンロード統計")
.accessibilityLabel("ダウンロード統計")
        }
        .padding(.trailing, 32)
    }

    private func filterChip(
        label: String,
        systemImage: String,
        selected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.system(size: 12))
                Text(label)
                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? palette.brand : palette.textSecondary)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .glassPill(interactive: true)
        }
        .buttonStyle(.plain)
    }

    private var batchRow: some View {
        let visibleIds = filteredTasks.map { $0.id }
        let allSelected = !visibleIds.isEmpty && visibleIds.allSatisfy { batchSelection.contains($0) }
        return HStack(spacing: 14) {
            Button {
                batchSelection = allSelected ? [] : Set(visibleIds)
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: allSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 18))
                        .foregroundStyle(allSelected ? palette.brand : palette.textMuted)
                    Text("すべてを選択")
                        .font(.system(size: 11, weight: .bold))
                        .kerning(1.1)
                        .foregroundStyle(palette.textMuted)
                }
            }
            .buttonStyle(.plain)
            Spacer()
            Text("\(batchSelection.count) / \(filteredTasks.count) 件選択中")
                .font(.system(size: 11, weight: .bold).monospacedDigit())
                .kerning(1.1)
                .foregroundStyle(palette.textMuted)
        }
        .padding(.horizontal, 48)
        .frame(height: 48)
    }

    private var taskList: some View {
        ScrollView {
            LazyVStack(spacing: 8) {
                ForEach(filteredTasks) { task in
                    TaskRowView(
                        state: state,
                        task: task,
                        palette: palette,
                        batchMode: batchMode,
                        selectedInBatch: batchSelection.contains(task.id),
                        onToggleBatch: { toggleBatchTask(task.id) },
                        onTap: { detailTask = task }
                    )
                }
            }
            .padding(.horizontal, 32)
            .padding(.top, 8)
            .padding(.bottom, 16)
        }
        .softScrollEdgeTop()
    }

    /// 本家 AppEmptyState: 中央にアイコン、文言、
    /// 「＋をクリックしてダウンロードを開始」の案内。カードにはしない。
    private var emptyState: some View {
        VStack(spacing: 18) {
            Image(systemName: "tray")
                .font(.system(size: 56, weight: .light))
                .foregroundStyle(palette.textMuted)
            Text(searchText.isEmpty
                 ? "このリストにタスクはありません"
                 : "条件に合うタスクが見つかりませんでした")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(palette.textPrimary)
                .multilineTextAlignment(.center)
            if searchText.isEmpty {
                HStack(spacing: 8) {
                    Button {
                        showCreateTask = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(palette.textSecondary)
                            .frame(width: 38, height: 38)
                            .glassDisc(interactive: true)
                    }
                    .buttonStyle(.plain)
                    .help("タスクを作成")
.accessibilityLabel("タスクを作成")
                    Text("をクリックしてダウンロードを開始")
                        .font(.system(size: 13))
                        .foregroundStyle(palette.textMuted)
                }
            }
        }
        .padding(24)
        .frame(maxWidth: 360)
    }

    private func startupErrorState(_ message: String) -> some View {
        VStack(spacing: 18) {
            Image(systemName: "exclamationmark.triangle")
                .font(.system(size: 48, weight: .light))
                .foregroundStyle(palette.error)
            Text("起動できませんでした")
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(palette.textPrimary)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(palette.textMuted)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
        }
        .padding(24)
        .frame(maxWidth: 460)
    }

    private func errorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(palette.error)
            Text(message)
                .font(.callout)
                .lineLimit(2)
            Spacer(minLength: 8)
            Button {
                state.lastError = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .frame(width: 24, height: 24)
                    .glassDisc(interactive: true)
            }
            .buttonStyle(.plain)
            .help("閉じる")
.accessibilityLabel("閉じる")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: 640)
        .glassCard(cornerRadius: 16, tint: palette.error)
    }

    // MARK: - 操作

    private func toggleBatchMode() {
        batchMode.toggle()
        if !batchMode {
            batchSelection = []
        }
    }

    private func toggleBatchTask(_ id: String) {
        if batchSelection.contains(id) {
            batchSelection.remove(id)
        } else {
            batchSelection.insert(id)
        }
    }

    private func pauseAction() {
        if batchMode {
            let ids = selectedTasks.filter { $0.canPause }.map { $0.id }
            Task { await state.pause(ids: ids) }
        } else {
            Task { await state.pauseAll() }
        }
    }

    private func resumeAction() {
        if batchMode {
            let ids = selectedTasks.filter { $0.canResume }.map { $0.id }
            Task { await state.resume(ids: ids) }
        } else {
            Task { await state.resumeAll() }
        }
    }

    private func deleteSelected(force: Bool) {
        let ids = Array(batchSelection)
        batchSelection = []
        batchMode = false
        Task { await state.delete(ids: ids, force: force) }
    }
}

/// 本家 SpeedMonitorCard の半円ゲージ（目盛り5本＋針）。
struct SpeedGauge: View {
    let fraction: Double
    let palette: TPalette

    var body: some View {
        Canvas { context, size in
            let radius = min(size.width / 2 - 6, size.height - 6)
            let center = CGPoint(x: size.width / 2, y: (size.height + radius) / 2)
            let clamped = min(max(fraction, 0), 1)

            for index in 0..<5 {
                let t = Double(index) / 4
                let angle = Double.pi + Double.pi * t
                let outer = radius - 2
                let inner = outer - 4
                var tick = Path()
                tick.move(to: CGPoint(x: center.x + cos(angle) * inner,
                                      y: center.y + sin(angle) * inner))
                tick.addLine(to: CGPoint(x: center.x + cos(angle) * outer,
                                         y: center.y + sin(angle) * outer))
                context.stroke(tick, with: .color(palette.textPrimary.opacity(0.18)),
                               style: StrokeStyle(lineWidth: 1.4, lineCap: .round))
            }

            var track = Path()
            track.addArc(center: center, radius: radius,
                         startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            context.stroke(track, with: .color(palette.textPrimary.opacity(0.12)),
                           style: StrokeStyle(lineWidth: 3, lineCap: .round))
            if clamped > 0 {
                var value = Path()
                value.addArc(center: center, radius: radius,
                             startAngle: .degrees(180),
                             endAngle: .degrees(180 + 180 * clamped),
                             clockwise: false)
                context.stroke(value, with: .color(palette.textPrimary),
                               style: StrokeStyle(lineWidth: 3, lineCap: .round))
            }

            let needleAngle = Double.pi + Double.pi * clamped
            var needle = Path()
            needle.move(to: center)
            needle.addLine(to: CGPoint(x: center.x + cos(needleAngle) * (radius - 6),
                                       y: center.y + sin(needleAngle) * (radius - 6)))
            context.stroke(needle, with: .color(palette.textPrimary),
                           style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            let hub = CGRect(x: center.x - 2.6, y: center.y - 2.6, width: 5.2, height: 5.2)
            context.fill(Path(ellipseIn: hub), with: .color(palette.textPrimary))
        }
    }
}
