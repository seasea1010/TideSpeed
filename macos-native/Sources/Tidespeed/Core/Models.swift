import Foundation

// Wire models mirroring the Go core's JSON (pkg/rest + pkg/base) and the
// Flutter client's api/model. Only the fields the native UI needs are
// decoded; unknown keys are ignored, so backend additions do not break us.

enum TaskStatus: String, Codable, CaseIterable {
    case ready
    case running
    case pause
    case wait
    case error
    case done

    var label: String {
        switch self {
        case .ready: return "待機中"
        case .running: return "ダウンロード中"
        case .pause: return "一時停止中"
        case .wait: return "待機中"
        case .error: return "失敗"
        case .done: return "完了"
        }
    }

    var isActive: Bool {
        self == .ready || self == .running || self == .pause || self == .wait
    }
}

struct TaskProgress: Codable {
    init() {}
    var used: Int64 = 0
    var speed: Int64 = 0
    var downloaded: Int64 = 0
    var uploadSpeed: Int64 = 0
    var uploaded: Int64 = 0

    enum CodingKeys: String, CodingKey {
        case used, speed, downloaded, uploadSpeed, uploaded
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        used = try c.decodeIfPresent(Int64.self, forKey: .used) ?? 0
        speed = try c.decodeIfPresent(Int64.self, forKey: .speed) ?? 0
        downloaded = try c.decodeIfPresent(Int64.self, forKey: .downloaded) ?? 0
        uploadSpeed = try c.decodeIfPresent(Int64.self, forKey: .uploadSpeed) ?? 0
        uploaded = try c.decodeIfPresent(Int64.self, forKey: .uploaded) ?? 0
    }
}

struct ResourceFile: Codable, Identifiable {
    init() {}
    var path: String = ""
    var name: String = ""
    var size: Int64 = 0

    var id: String { path + "/" + name }

    enum CodingKeys: String, CodingKey { case path, name, size }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        path = try c.decodeIfPresent(String.self, forKey: .path) ?? ""
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        size = try c.decodeIfPresent(Int64.self, forKey: .size) ?? 0
    }
}

struct TaskResource: Codable {
    init() {}
    var name: String = ""
    var size: Int64 = 0
    var range: Bool = false
    var files: [ResourceFile] = []

    enum CodingKeys: String, CodingKey { case name, size, range, files }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        size = try c.decodeIfPresent(Int64.self, forKey: .size) ?? 0
        range = try c.decodeIfPresent(Bool.self, forKey: .range) ?? false
        files = try c.decodeIfPresent([ResourceFile].self, forKey: .files) ?? []
    }
}

struct TaskOptions: Codable {
    init() {}
    var name: String = ""
    var path: String = ""

    enum CodingKeys: String, CodingKey { case name, path }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        path = try c.decodeIfPresent(String.self, forKey: .path) ?? ""
    }
}

struct TaskRequestInfo: Codable {
    init() {}
    var url: String = ""
    var labels: [String: String] = [:]

    enum CodingKeys: String, CodingKey { case url, labels }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        url = try c.decodeIfPresent(String.self, forKey: .url) ?? ""
        labels = try c.decodeIfPresent([String: String].self, forKey: .labels) ?? [:]
    }
}

struct TaskMeta: Codable {
    init() {}
    var res: TaskResource?
    var opts: TaskOptions = TaskOptions()
    var req: TaskRequestInfo = TaskRequestInfo()

    enum CodingKeys: String, CodingKey { case res, opts, req }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        res = try c.decodeIfPresent(TaskResource.self, forKey: .res)
        opts = try c.decodeIfPresent(TaskOptions.self, forKey: .opts) ?? TaskOptions()
        req = try c.decodeIfPresent(TaskRequestInfo.self, forKey: .req) ?? TaskRequestInfo()
    }
}

struct TaskErrorInfo: Codable {
    init() {}
    var code: String = ""
    var detail: String = ""

    enum CodingKeys: String, CodingKey { case code, detail }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decodeIfPresent(String.self, forKey: .code) ?? ""
        detail = try c.decodeIfPresent(String.self, forKey: .detail) ?? ""
    }
}

struct DownloadTask: Codable, Identifiable {
    var id: String
    var name: String = ""
    var `protocol`: String?
    var status: TaskStatus
    /// BT等でアップロード中か（本家の上り合計の集計条件に使う）。
    var uploading: Bool = false
    var progress: TaskProgress = TaskProgress()
    var meta: TaskMeta = TaskMeta()
    var error: TaskErrorInfo?
    var createdAt: String = ""

    enum CodingKeys: String, CodingKey {
        case id, name, `protocol`, status, uploading, progress, meta, error, createdAt
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        `protocol` = try c.decodeIfPresent(String.self, forKey: .protocol)
        status = try c.decodeIfPresent(TaskStatus.self, forKey: .status) ?? .ready
        uploading = try c.decodeIfPresent(Bool.self, forKey: .uploading) ?? false
        progress = try c.decodeIfPresent(TaskProgress.self, forKey: .progress) ?? TaskProgress()
        meta = try c.decodeIfPresent(TaskMeta.self, forKey: .meta) ?? TaskMeta()
        error = try c.decodeIfPresent(TaskErrorInfo.self, forKey: .error)
        createdAt = try c.decodeIfPresent(String.self, forKey: .createdAt) ?? ""
    }

    var totalSize: Int64 { meta.res?.size ?? 0 }

    var fraction: Double {
        guard totalSize > 0 else { return status == .done ? 1 : 0 }
        return min(1, max(0, Double(progress.downloaded) / Double(totalSize)))
    }

    var filePath: String {
        let dir = meta.opts.path
        if dir.isEmpty { return name }
        return (dir as NSString).appendingPathComponent(name)
    }

    /// 本家と同じく req.labels["tidespeed.tags"]（カンマ区切り）から読む。
    var tags: [String] {
        guard let raw = meta.req.labels["tidespeed.tags"] else { return [] }
        return raw.split(separator: ",").map {
            $0.trimmingCharacters(in: .whitespaces)
        }.filter { !$0.isEmpty }
    }

    var canPause: Bool { status == .running || status == .wait || status == .ready }
    var canResume: Bool { status == .pause || status == .error }

    var displayName: String {
        if !name.isEmpty { return name }
        if let resName = meta.res?.name, !resName.isEmpty { return resName }
        return id
    }
}

struct DuplicateWarning: Codable {
    init() {}
    var taskId: String = ""
    var taskName: String = ""
    var reason: String = ""

    enum CodingKeys: String, CodingKey { case taskId, taskName, reason }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        taskId = try c.decodeIfPresent(String.self, forKey: .taskId) ?? ""
        taskName = try c.decodeIfPresent(String.self, forKey: .taskName) ?? ""
        reason = try c.decodeIfPresent(String.self, forKey: .reason) ?? ""
    }
}

struct ResolveResult: Codable, Identifiable {
    init() {}
    var id: String = ""
    var res: TaskResource = TaskResource()
    var suggestedDownloadDir: String = ""
    var duplicates: [DuplicateWarning] = []

    enum CodingKeys: String, CodingKey { case id, res, suggestedDownloadDir, duplicates }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(String.self, forKey: .id) ?? ""
        res = try c.decodeIfPresent(TaskResource.self, forKey: .res) ?? TaskResource()
        suggestedDownloadDir = try c.decodeIfPresent(String.self, forKey: .suggestedDownloadDir) ?? ""
        duplicates = try c.decodeIfPresent([DuplicateWarning].self, forKey: .duplicates) ?? []
    }
}

/// The subset of the downloader config the native settings screen edits.
/// Writes go through partial PUTs, so untouched backend fields (extra,
/// rules, categories, ...) are preserved by the core's merge.
struct DownloaderConfig: Codable {
    init() {}
    var downloadDir: String = ""
    var maxRunning: Int = 0
    var autoStartTasks: Bool = false
    var autoCategorize: Bool?

    enum CodingKeys: String, CodingKey {
        case downloadDir, maxRunning, autoStartTasks, autoCategorize
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        downloadDir = try c.decodeIfPresent(String.self, forKey: .downloadDir) ?? ""
        maxRunning = try c.decodeIfPresent(Int.self, forKey: .maxRunning) ?? 0
        autoStartTasks = try c.decodeIfPresent(Bool.self, forKey: .autoStartTasks) ?? false
        autoCategorize = try c.decodeIfPresent(Bool.self, forKey: .autoCategorize)
    }
}

enum Format {
    static func bytes(_ value: Int64) -> String {
        let units = ["B", "KB", "MB", "GB", "TB"]
        var size = Double(value)
        var unit = 0
        while size >= 1024, unit < units.count - 1 {
            size /= 1024
            unit += 1
        }
        if unit == 0 { return "\(value) B" }
        return String(format: "%.1f %@", size, units[unit])
    }

    static func speed(_ value: Int64) -> String {
        bytes(value) + "/s"
    }

    /// 本家の速度表示（値と単位を別々に組む）用。
    static func speedParts(_ value: Int64) -> (value: String, unit: String) {
        let value = max(0, value)
        let units = ["B/s", "KB/s", "MB/s", "GB/s", "TB/s"]
        var size = Double(value)
        var unit = 0
        while size >= 1024, unit < units.count - 1 {
            size /= 1024
            unit += 1
        }
        if unit == 0 { return ("\(value)", units[0]) }
        return (String(format: "%.1f", size), units[unit])
    }

    static func eta(remaining: Int64, speed: Int64) -> String {
        guard speed > 0, remaining > 0 else { return "—" }
        let seconds = remaining / speed
        if seconds < 60 { return "残り \(seconds)秒" }
        if seconds < 3600 { return "残り \(seconds / 60)分" }
        let hours = seconds / 3600
        let minutes = (seconds % 3600) / 60
        return "残り \(hours)時間\(minutes)分"
    }
}
