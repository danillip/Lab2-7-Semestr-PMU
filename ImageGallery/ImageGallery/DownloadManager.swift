import UIKit

// ==================== ЗАГРУЗКА С ПРОГРЕССОМ И ПРИОРИТЕТАМИ ====================

final class DownloadTask {
    let url: URL
    var priority: Float {
        didSet { sessionTask?.priority = priority }
    }
    var onProgress: ((Double) -> Void)?
    var onFinish: ((Result<UIImage, Error>) -> Void)?

    fileprivate var data = Data()
    fileprivate weak var sessionTask: URLSessionDataTask?

    init(url: URL, priority: Float = URLSessionTask.defaultPriority) {
        self.url = url
        self.priority = priority
    }
}

final class DownloadManager: NSObject, URLSessionDataDelegate {
    static let shared = DownloadManager()

    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.waitsForConnectivity = true
        cfg.httpMaximumConnectionsPerHost = 3
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
    }()

    private var tasks: [URL: DownloadTask] = [:]
    private var expectedLen: [URL: Int64] = [:]

    func start(_ task: DownloadTask) {
        if let ex = tasks[task.url] {
            ex.priority = task.priority
            ex.onProgress = task.onProgress
            ex.onFinish   = task.onFinish
            ex.sessionTask?.priority = task.priority
            return
        }
        let t = session.dataTask(with: task.url)
        t.priority = task.priority
        task.sessionTask = t
        tasks[task.url] = task
        t.resume()
    }

    func deprioritizeAll(except url: URL) {
        for (u, t) in tasks where u != url {
            t.priority = URLSessionTask.defaultPriority
            t.sessionTask?.priority = t.priority
        }
    }

    // MARK: URLSessionDataDelegate
    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask,
                    didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        guard let url = dataTask.originalRequest?.url, let task = tasks[url] else {
            completionHandler(.cancel); return
        }
        expectedLen[url] = response.expectedContentLength
        task.data.removeAll(keepingCapacity: true)
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard let url = dataTask.originalRequest?.url, let task = tasks[url] else { return }
        task.data.append(data)
        let total = Double(expectedLen[url] ?? 0)
        let progress = total > 0 ? Double(task.data.count) / total : 0
        DispatchQueue.main.async { task.onProgress?(progress) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let url = task.originalRequest?.url, let dtask = tasks[url] else { return }
        defer { tasks.removeValue(forKey: url); expectedLen.removeValue(forKey: url) }

        if let error = error {
            DispatchQueue.main.async { dtask.onFinish?(.failure(error)) }
            return
        }
        guard let image = UIImage(data: dtask.data) else {
            DispatchQueue.main.async {
                dtask.onFinish?(.failure(NSError(domain: "Decode", code: -1)))
            }
            return
        }
        DispatchQueue.main.async { dtask.onFinish?(.success(image)) }
    }
}
