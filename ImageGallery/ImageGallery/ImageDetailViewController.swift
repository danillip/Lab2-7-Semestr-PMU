import UIKit

// ==================== ЭкранЧИК просмотра фотошки ====================

final class ImageDetailViewController: UIViewController, UIScrollViewDelegate {

    private let scrollView = UIScrollView()
    private let imageView = UIImageView()
    private let progress = UIProgressView(progressViewStyle: .default)

    var image: UIImage? {
        didSet {
            imageView.image = image
            if let s = image?.size {
                imageView.frame = CGRect(origin: .zero, size: s)
                scrollView.contentSize = s
                fitToScreen(); centerIfNeeded()
            }
        }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Просмотр"

        scrollView.frame = view.bounds
        scrollView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scrollView.minimumZoomScale = 0.25
        scrollView.maximumZoomScale = 6
        scrollView.delegate = self
        view.addSubview(scrollView)

        imageView.contentMode = .scaleAspectFit
        imageView.isUserInteractionEnabled = true
        scrollView.addSubview(imageView)

        progress.translatesAutoresizingMaskIntoConstraints = false
        progress.isHidden = true
        view.addSubview(progress)
        NSLayoutConstraint.activate([
            progress.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            progress.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            progress.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
            progress.heightAnchor.constraint(equalToConstant: 3)
        ])

        let dbl = UITapGestureRecognizer(target: self, action: #selector(doubleTap(_:)))
        dbl.numberOfTapsRequired = 2
        scrollView.addGestureRecognizer(dbl)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        fitToScreen(); centerIfNeeded()
    }

    func viewForZooming(in _: UIScrollView) -> UIView? { imageView }
    func scrollViewDidZoom(_: UIScrollView) { centerIfNeeded() }

    private func fitToScreen() {
        guard let img = image, scrollView.bounds.size != .zero else { return }
        let minScale = min(scrollView.bounds.width / img.size.width,
                           scrollView.bounds.height / img.size.height)
        scrollView.minimumZoomScale = max(0.05, min(minScale, 1.0))
        if scrollView.zoomScale < scrollView.minimumZoomScale
            || abs(scrollView.zoomScale - 1.0) < 0.001 {
            scrollView.setZoomScale(scrollView.minimumZoomScale, animated: false)
        }
    }

    private func centerIfNeeded() {
        let b = scrollView.bounds.size
        var f = imageView.frame
        f.origin.x = f.width  < b.width  ? (b.width  - f.width)  / 2 : 0
        f.origin.y = f.height < b.height ? (b.height - f.height) / 2 : 0
        imageView.frame = f
    }

    @objc private func doubleTap(_ g: UITapGestureRecognizer) {
        let p = g.location(in: imageView)
        let newScale: CGFloat = (abs(scrollView.zoomScale - scrollView.minimumZoomScale) < 0.001)
            ? min(scrollView.maximumZoomScale, scrollView.minimumZoomScale * 2)
            : scrollView.minimumZoomScale
        let w = scrollView.bounds.width / newScale
        let h = scrollView.bounds.height / newScale
        let rect = CGRect(x: p.x - w/2, y: p.y - h/2, width: w, height: h)
        scrollView.zoom(to: rect, animated: true)
    }

    // Обновление прогресса (для сетевой докачки полного качества)
    func showProgress(_ value: Double) {
        progress.isHidden = false
        progress.progress = Float(value)
        if value >= 1.0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { self.progress.isHidden = true }
        }
    }
}
