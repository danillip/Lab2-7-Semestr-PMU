import UIKit

final class ImageViewController: UIViewController, UIScrollViewDelegate {

    // MARK: - UI
    @IBOutlet weak var scrollView: UIScrollView!  // Можешь добавить в сториборде; но я создам программно ниже
    private let imageView = UIImageView()
    private let progressView = UIProgressView(progressViewStyle: .default)
    private var currentImage: UIImage? {
        didSet {
            imageView.image = currentImage
            imageView.frame = CGRect(origin: .zero, size: currentImage?.size ?? .zero)
            scrollView.contentSize = imageView.frame.size
            fitImageToScreen()
            centerImageIfNeeded()
        }
    }

    // Если подключаешь scrollView из storyboard — закомментируй этот didSet
    private func ensureScrollViewIfNeeded() {
        if scrollView == nil {
            let sv = UIScrollView(frame: view.bounds)
            sv.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(sv)
            scrollView = sv
        }
    }

    // MARK: - Life cycle
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Галерея"
        view.backgroundColor = .systemBackground

        // Кнопки навигации
        navigationItem.leftBarButtonItem  = UIBarButtonItem(title: "Локально", style: .plain, target: self, action: #selector(loadLocal))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "URL", style: .plain, target: self, action: #selector(selectURL))

        // ScrollView setup
        ensureScrollViewIfNeeded()
        scrollView.delegate = self
        scrollView.minimumZoomScale = 0.25
        scrollView.maximumZoomScale = 6.0
        scrollView.addSubview(imageView)
        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true

        // Прогресс
        progressView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(progressView)
        NSLayoutConstraint.activate([
            progressView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            progressView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            progressView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            progressView.heightAnchor.constraint(equalToConstant: 3)
        ])
        progressView.isHidden = true

        // Дабл-тап
        let dbl = UITapGestureRecognizer(target: self, action: #selector(handleDoubleTap(_:)))
        dbl.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(dbl)

        // Показать что-то сразу
        loadLocal()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        fitImageToScreen()
        centerImageIfNeeded()
    }

    // MARK: - Actions

    /// Локальное изображение из ассетов
    @objc private func loadLocal() {
        let ac = UIAlertController(title: "Локальные фото", message: nil, preferredStyle: .actionSheet)
        let names = ["autumn", "lake", "cosmos"]   // названия ассетов
        for n in names {
            ac.addAction(UIAlertAction(title: n, style: .default, handler: { [weak self] _ in
                self?.currentImage = UIImage(named: n)
            }))
        }
        ac.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(ac, animated: true)
    }

    /// Выбор URL из списка демо (можешь подставить свой)
    @objc private func selectURL() {
        let ac = UIAlertController(title: "Выбери изображение", message: nil, preferredStyle: .actionSheet)
        for (title, url) in DemoURLs.samples {
            ac.addAction(UIAlertAction(title: title, style: .default, handler: { [weak self] _ in
                self?.startDownload(url)
            }))
        }
        ac.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        present(ac, animated: true)
    }

    /// Старт приоритетной закачки
    private func startDownload(_ url: URL) {
        // Понижаем приоритет всем остальным, а выбранной — высокий
        DownloadManager.shared.deprioritizeAll(except: url)

        let task = DownloadTask(url: url, priority: URLSessionTask.highPriority)
        progressView.progress = 0
        progressView.isHidden = false

        // Прогресс и инкрементальная картинка
        task.onProgress = { [weak self] progress, partialImage in
            self?.progressView.progress = Float(progress)
            if let img = partialImage { self?.currentImage = img }
        }
        task.onFinish = { [weak self] result in
            self?.progressView.isHidden = true
            switch result {
            case .success(let img):
                self?.currentImage = img
            case .failure(let err):
                self?.showAlert("Ошибка загрузки: \(err.localizedDescription)")
            }
        }
        DownloadManager.shared.start(task)
    }

    // MARK: - UIScrollViewDelegate
    func viewForZooming(in scrollView: UIScrollView) -> UIView? { imageView }
    func scrollViewDidZoom(_ scrollView: UIScrollView) { centerImageIfNeeded() }

    // MARK: - Layout helpers
    private func fitImageToScreen() {
        guard let img = currentImage, scrollView.bounds.size != .zero else { return }
        let size = img.size
        let bounds = scrollView.bounds.size
        let minScale = min(bounds.width / size.width, bounds.height / size.height)
        scrollView.minimumZoomScale = max(0.05, min(minScale, 1.0))
        if scrollView.zoomScale < scrollView.minimumZoomScale || abs(scrollView.zoomScale - 1.0) < 0.001 {
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: false)
        }
    }

    private func centerImageIfNeeded() {
        let bounds = scrollView.bounds.size
        var frame = imageView.frame
        frame.origin.x = frame.width  < bounds.width  ? (bounds.width  - frame.width)  / 2 : 0
        frame.origin.y = frame.height < bounds.height ? (bounds.height - frame.height) / 2 : 0
        imageView.frame = frame
    }

    // MARK: - Gestures
    @objc private func handleDoubleTap(_ gr: UITapGestureRecognizer) {
        let point = gr.location(in: imageView)
        let newScale: CGFloat = (abs(scrollView.zoomScale - scrollView.minimumZoomScale) < 0.001)
            ? min(scrollView.maximumZoomScale, scrollView.minimumZoomScale * 2)
            : scrollView.minimumZoomScale

        let w = scrollView.bounds.width / newScale
        let h = scrollView.bounds.height / newScale
        let rect = CGRect(x: point.x - w/2, y: point.y - h/2, width: w, height: h)
        scrollView.zoom(to: rect, animated: true)
    }

    // MARK: - Utils
    private func showAlert(_ msg: String) {
        let a = UIAlertController(title: "Сообщение", message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }
}
