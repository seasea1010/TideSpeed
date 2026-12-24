import Clibgopeed
import Foundation

/// Bridge to the Go download core (libgopeed.dylib, bind/desktop).
///
/// The Flutter client talks to the same library through dart:ffi: Start
/// boots the runtime in-process with apiEnable=false (no HTTP server, no
/// token), then every API call is an InvokeAsync dispatch mirroring the
/// REST routes. This class is the Swift equivalent.
final class GopeedCore {
    static let shared = GopeedCore()

    enum CoreError: LocalizedError {
        case startFailed(String)
        case api(String)
        case decode(String)

        var errorDescription: String? {
            switch self {
            case .startFailed(let message): return message
            case .api(let message): return message
            case .decode(let message): return message
            }
        }
    }

    private let lock = NSLock()
    private var nextRequestID: UInt64 = 1
    private var pending: [UInt64: CheckedContinuation<Data, Error>] = [:]
    private var eventHandler: ((Data) -> Void)?
    private(set) var isStarted = false

    private init() {}

    // MARK: - Lifecycle

    /// Storage lives in ~/Library/Application Support/<bundle id>, the
    /// same directory the Flutter build uses (path_provider), so tasks
    /// and settings carry over between the two Mac builds.
    static func storageDirectory() -> String {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
        let bundleID = Bundle.main.bundleIdentifier ?? "com.seasea1010.tidespeed"
        let dir = base.appendingPathComponent(bundleID, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.path
    }

    func start() throws {
        lock.lock()
        defer { lock.unlock() }
        if isStarted { return }

        let config: [String: Any] = [
            "network": "tcp",
            "address": "127.0.0.1:0",
            "apiEnable": false,
            "storage": "bolt",
            "storageDir": Self.storageDirectory(),
            "refreshInterval": 0,
            "apiToken": "",
        ]
        let data = try JSONSerialization.data(withJSONObject: config)
        let json = String(decoding: data, as: UTF8.self)

        let result = json.withCString { cfg in
            Start(UnsafeMutablePointer(mutating: cfg))
        }
        if let errorPtr = result.r1 {
            let message = String(cString: errorPtr)
            FreeCString(errorPtr)
            throw CoreError.startFailed(message)
        }
        isStarted = true
    }

    func stop() {
        lock.lock()
        let wasStarted = isStarted
        isStarted = false
        let continuations = pending.values
        pending.removeAll()
        lock.unlock()
        guard wasStarted else { return }
        SubscribeTaskEvents(0, 0)
        Stop()
        for continuation in continuations {
            continuation.resume(throwing: CoreError.api("Tidespeed core stopped"))
        }
    }

    // MARK: - Invoke

    /// Raw dispatch. Returns the `data` payload of the result envelope.
    func invoke(method: String, path: String, query: String = "", body: Data? = nil) async throws -> Data {
        let bodyString = body.map { String(decoding: $0, as: UTF8.self) } ?? ""
        let envelope: Data = try await withCheckedThrowingContinuation { continuation in
            lock.lock()
            let requestID = nextRequestID
            nextRequestID += 1
            pending[requestID] = continuation
            lock.unlock()

            method.withCString { methodPtr in
                path.withCString { pathPtr in
                    query.withCString { queryPtr in
                        bodyString.withCString { bodyPtr in
                            InvokeAsync(
                                UnsafeMutablePointer(mutating: methodPtr),
                                UnsafeMutablePointer(mutating: pathPtr),
                                UnsafeMutablePointer(mutating: queryPtr),
                                UnsafeMutablePointer(mutating: bodyPtr),
                                requestID,
                                invokeCallbackAddress
                            )
                        }
                    }
                }
            }
        }
        return try Self.unwrapEnvelope(envelope)
    }

    func invoke<T: Decodable>(
        _ type: T.Type, method: String, path: String, query: String = "", body: Data? = nil
    ) async throws -> T {
        let data = try await invoke(method: method, path: path, query: query, body: body)
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw CoreError.decode("応答の解析に失敗しました: \(error.localizedDescription)")
        }
    }

    private static func unwrapEnvelope(_ data: Data) throws -> Data {
        guard
            let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let code = object["code"] as? Int
        else {
            throw CoreError.decode("応答の形式が不正です")
        }
        if code != 0 {
            let message = (object["msg"] as? String) ?? "API error \(code)"
            throw CoreError.api(message.isEmpty ? "API error \(code)" : message)
        }
        guard let payload = object["data"] else { return Data("null".utf8) }
        if payload is NSNull { return Data("null".utf8) }
        // data is often a top-level fragment (task creation returns the
        // task id string, pause/continue/delete return booleans or
        // strings). JSONSerialization.data(withJSONObject:) raises an
        // uncatchable NSException on fragments, which aborts the app,
        // so fragments go through a one-element array wrapper instead.
        if payload is [String: Any] || payload is [Any] {
            return try JSONSerialization.data(withJSONObject: payload)
        }
        guard JSONSerialization.isValidJSONObject([payload]) else {
            throw CoreError.decode("応答の形式が不正です")
        }
        let wrapped = try JSONSerialization.data(withJSONObject: [payload])
        return wrapped.subdata(in: 1..<(wrapped.count - 1))
    }

    fileprivate func complete(requestID: UInt64, success: Bool, payload: Data) {
        lock.lock()
        let continuation = pending.removeValue(forKey: requestID)
        lock.unlock()
        guard let continuation else { return }
        if success {
            continuation.resume(returning: payload)
        } else {
            continuation.resume(throwing: CoreError.api(String(decoding: payload, as: UTF8.self)))
        }
    }

    // MARK: - Task events

    /// mask bits: 1=done, 2=error, 64=virustotal (same as the Flutter client).
    func subscribeTaskEvents(mask: UInt64, handler: @escaping (Data) -> Void) {
        lock.lock()
        eventHandler = handler
        lock.unlock()
        SubscribeTaskEvents(mask, mask == 0 ? 0 : taskEventCallbackAddress)
    }

    fileprivate func deliverEvent(_ data: Data) {
        lock.lock()
        let handler = eventHandler
        lock.unlock()
        handler?(data)
    }
}

// MARK: - C callbacks
//
// The Go side stores these as raw function pointers, so they must be
// non-capturing @convention(c) functions. Payload ownership passes to us;
// always FreeCString after copying.

private let invokeCallback: @convention(c) (UInt64, Int32, UnsafeMutablePointer<CChar>?) -> Void = {
    requestID, success, payload in
    var data = Data()
    if let payload {
        data = Data(String(cString: payload).utf8)
        FreeCString(payload)
    }
    GopeedCore.shared.complete(requestID: requestID, success: success != 0, payload: data)
}

private let taskEventCallback: @convention(c) (UnsafeMutablePointer<CChar>?) -> Void = { payload in
    guard let payload else { return }
    let data = Data(String(cString: payload).utf8)
    FreeCString(payload)
    GopeedCore.shared.deliverEvent(data)
}

private var invokeCallbackAddress: UInt {
    UInt(bitPattern: unsafeBitCast(invokeCallback, to: UnsafeRawPointer.self))
}

private var taskEventCallbackAddress: UInt {
    UInt(bitPattern: unsafeBitCast(taskEventCallback, to: UnsafeRawPointer.self))
}
