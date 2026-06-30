import Foundation
import Combine

/// Runs latency, download, and upload measurements against Cloudflare's public
/// speed-test endpoints (the same backend used by speed.cloudflare.com).
///
/// Both throughput phases open several connections **in parallel** — a single
/// TCP stream cannot fill a multi-gigabit link over a high-latency path
/// (bandwidth-delay product), which is why a one-connection probe reads far
/// below the line's real capacity and can stall at 0 on fast Wi-Fi. Real speed
/// tests (Ookla, Fast.com, …) all fan out across many streams for the same
/// reason.
///
/// Download: N concurrent streaming connections, each looping fixed-size chunks
///           via a delegate on a serial queue so byte counting stays accurate.
/// Upload:   N concurrent loops POSTing fixed-size chunks to `__up`, timing each
///           completion (the request only finishes once the server has the body,
///           avoiding the buffered-`didSendBodyData` artifact).
/// Latency:  times the round-trip of several tiny `__down?bytes=0` requests.
@MainActor
final class SpeedTester: ObservableObject {

    enum Phase: Equatable {
        case idle, latency, download, upload, finished
        case failed(String)

        var label: String {
            switch self {
            case .idle:     return "Ready"
            case .latency:  return "Measuring latency…"
            case .download: return "Testing download…"
            case .upload:   return "Testing upload…"
            case .finished: return "Done"
            case .failed:   return "Failed"
            }
        }
    }

    // Published state for the UI.
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var liveMbps: Double = 0
    @Published private(set) var downloadMbps: Double?
    @Published private(set) var uploadMbps: Double?
    @Published private(set) var pingMs: Double?
    @Published private(set) var jitterMs: Double?
    @Published private(set) var isRunning = false

    var hasResults: Bool { downloadMbps != nil || uploadMbps != nil }

    // Tuning. Each phase fans out across `parallelStreams` connections and loops
    // fixed-size chunks until the time window fills.
    private let measureWindow: TimeInterval = 8     // seconds per phase
    private let parallelStreams = 6                  // concurrent connections per phase
    private let downloadChunk = 25_000_000           // bytes per download request
    private let uploadChunk = 8_000_000              // bytes per upload request

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        config.timeoutIntervalForRequest = 30
        config.allowsCellularAccess = true
        // Allow many simultaneous connections to the same host for the upload fan-out.
        config.httpMaximumConnectionsPerHost = 12
        return URLSession(configuration: config)
    }()

    func start() async {
        guard !isRunning else { return }
        isRunning = true
        downloadMbps = nil
        uploadMbps = nil
        pingMs = nil
        jitterMs = nil
        liveMbps = 0

        do {
            phase = .latency
            let (ping, jitter) = try await measureLatency()
            pingMs = ping
            jitterMs = jitter

            phase = .download
            liveMbps = 0
            downloadMbps = try await measureDownload()

            phase = .upload
            liveMbps = 0
            uploadMbps = try await measureUpload()

            liveMbps = 0
            phase = .finished
        } catch is CancellationError {
            phase = .idle
        } catch {
            phase = .failed(error.localizedDescription)
        }
        isRunning = false
    }

    // MARK: - Latency

    private func measureLatency() async throws -> (ping: Double, jitter: Double) {
        var samples: [Double] = []
        let url = URL(string: "https://speed.cloudflare.com/__down?bytes=0")!
        for _ in 0..<6 {
            let start = Date()
            var req = URLRequest(url: url)
            req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
            _ = try await session.data(for: req)
            samples.append(Date().timeIntervalSince(start) * 1000)
        }
        // Drop the slowest sample (often a cold-start outlier).
        let kept = Array(samples.sorted().dropLast())
        let ping = kept.reduce(0, +) / Double(kept.count)
        var jitter = 0.0
        if kept.count > 1 {
            let diffs = zip(kept, kept.dropFirst()).map { abs($0 - $1) }
            jitter = diffs.reduce(0, +) / Double(diffs.count)
        }
        return (ping, jitter)
    }

    // MARK: - Download

    private func measureDownload() async throws -> Double {
        // A fresh probe (and its own URLSession) per run so cancelled tasks from a
        // previous test can never leak their callbacks into this one — that stale
        // bookkeeping was what made repeated tests resolve to 0 / undercount.
        let probe = DownloadProbe()
        return try await probe.run(chunkBytes: downloadChunk,
                                   streams: parallelStreams,
                                   window: measureWindow) { [weak self] mbps in
            Task { @MainActor in self?.liveMbps = mbps }
        }
    }

    // MARK: - Upload

    private func measureUpload() async throws -> Double {
        let url = URL(string: "https://speed.cloudflare.com/__up")!
        let payload = Data(count: uploadChunk)   // zero-filled payload is fine for throughput
        let chunk = uploadChunk
        let session = self.session
        let counter = ByteCounter()
        let start = Date()
        let deadline = start.addingTimeInterval(measureWindow)

        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<parallelStreams {
                group.addTask { [weak self] in
                    while Date() < deadline {
                        try Task.checkCancellation()
                        var req = URLRequest(url: url)
                        req.httpMethod = "POST"
                        req.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
                        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
                        _ = try await session.upload(for: req, from: payload)
                        let total = await counter.add(chunk)
                        let elapsed = Date().timeIntervalSince(start)
                        if elapsed > 0, let self {
                            let mbps = Double(total) * 8 / elapsed / 1_000_000
                            await MainActor.run { self.liveMbps = mbps }
                        }
                    }
                }
            }
            try await group.waitForAll()
        }

        let total = await counter.total
        let elapsed = Date().timeIntervalSince(start)
        return elapsed > 0 ? Double(total) * 8 / elapsed / 1_000_000 : 0
    }
}

/// Thread-safe running byte total shared across the parallel upload streams.
private actor ByteCounter {
    private(set) var total = 0
    func add(_ n: Int) -> Int { total += n; return total }
}

/// Delegate-driven download probe running several connections in parallel. All
/// byte accounting and stream bookkeeping happens on one serial delegate queue,
/// so counts stay accurate even when chunks from every stream arrive at once.
private final class DownloadProbe: NSObject, URLSessionDataDelegate {
    private var session: URLSession!
    private var chunkBytes = 25_000_000
    private var streams = 6
    private var totalBytes = 0
    private var start: Date?
    private var window: TimeInterval = 8
    private var onProgress: ((Double) -> Void)?
    private var continuation: CheckedContinuation<Double, Error>?
    private var lastUI: Date = .distantPast
    private var stopped = false
    private var active = 0          // streams currently in flight
    private var firstError: Error?

    override init() {
        super.init()
        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1   // serialize delegate callbacks + bookkeeping
        let cfg = URLSessionConfiguration.ephemeral
        cfg.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        cfg.timeoutIntervalForRequest = 30
        cfg.allowsCellularAccess = true
        cfg.httpMaximumConnectionsPerHost = 12
        session = URLSession(configuration: cfg, delegate: self, delegateQueue: queue)
    }

    /// Opens `streams` connections that each loop fixed-size chunk requests until
    /// the window elapses, summing bytes received across all of them, then
    /// resolves with sustained Mbps.
    func run(chunkBytes: Int, streams: Int, window: TimeInterval,
             onProgress: @escaping (Double) -> Void) async throws -> Double {
        self.chunkBytes = chunkBytes
        self.streams = streams
        self.window = window
        self.onProgress = onProgress
        totalBytes = 0
        start = nil
        lastUI = .distantPast
        stopped = false
        active = 0
        firstError = nil

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { cont in
                self.continuation = cont
                // Launch the initial streams on the delegate queue so every
                // mutation of `active`/`totalBytes` happens on that serial queue.
                self.session.delegateQueue.addOperation {
                    for _ in 0..<self.streams { self.startChunk() }
                }
            }
        } onCancel: {
            self.stopped = true
        }
    }

    /// Starts one chunk request. Always invoked on the serial delegate queue.
    private func startChunk() {
        active += 1
        let url = URL(string: "https://speed.cloudflare.com/__down?bytes=\(chunkBytes)")!
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        session.dataTask(with: req).resume()
    }

    private func mbps(_ b: Int, _ seconds: TimeInterval) -> Double {
        seconds > 0 ? Double(b) * 8 / seconds / 1_000_000 : 0
    }

    private func finish() {
        guard let cont = continuation else { return }
        continuation = nil
        stopped = true
        if let start, totalBytes > 0 {
            cont.resume(returning: mbps(totalBytes, Date().timeIntervalSince(start)))
        } else if let firstError {
            cont.resume(throwing: firstError)
        } else {
            cont.resume(returning: 0)
        }
        // Tear the session down so any in-flight cancellations finish quietly
        // against a dead session instead of firing callbacks later.
        session.invalidateAndCancel()
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        if start == nil { start = Date() }
        totalBytes += data.count
        guard let start else { return }
        let now = Date()
        let elapsed = now.timeIntervalSince(start)
        // Skip the first fraction of a second so the live gauge doesn't spike on a
        // tiny-elapsed sample before throughput has settled.
        if elapsed > 0.25, now.timeIntervalSince(lastUI) > 0.1 {
            lastUI = now
            onProgress?(mbps(totalBytes, elapsed))
        }
        // Window reached: stop this stream now; the others self-cancel on their
        // next byte, so no task tracking is needed.
        if elapsed >= window {
            stopped = true
            dataTask.cancel()
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        active -= 1
        let elapsed = start.map { Date().timeIntervalSince($0) } ?? 0
        let isCancel = (error as NSError?)?.code == NSURLErrorCancelled

        // A chunk finished cleanly and we still have time — keep this stream busy.
        if !stopped, error == nil, elapsed < window {
            startChunk()
            return
        }
        if let error, !isCancel, firstError == nil {
            firstError = error
        }
        // Resolve only once every stream has wound down.
        if active <= 0 {
            finish()
        }
    }
}
