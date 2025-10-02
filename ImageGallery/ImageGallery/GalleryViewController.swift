import UIKit
import UniformTypeIdentifiers

// ЧТо то типо модели
struct GalleryItem: Hashable {
    enum Source: Hashable {
        case local(name: String)
        case remote(url: URL)
        case dropped
    }
    let id = UUID()
    var image: UIImage?   // миниатюрка
    var source: Source
    var title: String
}

final class GalleryViewController: UIViewController,
    UICollectionViewDelegate, UICollectionViewDropDelegate {

    // MARK: - Свойства
    private var collectionView: UICollectionView!
    private var data: [GalleryItem] = []

    // TODO: - ЖЦ
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Галерея"
        view.backgroundColor = .systemBackground

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            title: "URL",
            style: .plain,
            target: self,
            action: #selector(addFromURL)
        )

        // Сеточка как в прошлом семе
        let layout = UICollectionViewFlowLayout()
        layout.minimumLineSpacing = 10
        layout.minimumInteritemSpacing = 10
        layout.sectionInset = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)

        collectionView = UICollectionView(frame: view.bounds, collectionViewLayout: layout)
        collectionView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        collectionView.backgroundColor = .systemBackground
        collectionView.register(ImageCell.self, forCellWithReuseIdentifier: ImageCell.reuseID)
        collectionView.register(AddDropCell.self, forCellWithReuseIdentifier: AddDropCell.reuseID)
        collectionView.dataSource = self
        collectionView.delegate = self
        view.addSubview(collectionView)

        // Drag & Drop (приём) по крайней мере попаытка
        collectionView.dropDelegate = self
        collectionView.dragInteractionEnabled = false

        // Тап по коллекции ТОЛЬКО для дроп-зоны
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleCollectionTap(_:)))
        tap.cancelsTouchesInView = false   // чтобы didSelectItemAt вызывался на обычных ячейках
        collectionView.addGestureRecognizer(tap)

        // gal_1..gal_N
        let local = loadAssetsSeries()
        data.append(contentsOf: local)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let flow = collectionView.collectionViewLayout as? UICollectionViewFlowLayout {
            let columns: CGFloat = 3
            let inset = flow.sectionInset.left + flow.sectionInset.right
            let spacing = flow.minimumInteritemSpacing * (columns - 1)
            let w = floor((collectionView.bounds.width - inset - spacing) / columns)
            flow.itemSize = CGSize(width: w, height: w)
        }
    }

    // TODO: - Утилиты (ассеты, миниатюры, алерты)
    private func loadAssetsSeries(prefix: String = "gal_") -> [GalleryItem] {
        var items: [GalleryItem] = []
        var i = 1
        while true {
            let name = "\(prefix)\(i)"
            guard let img = UIImage(named: name) else { break }
            let thumb = thumbnail(from: img)
            items.append(.init(image: thumb, source: .local(name: name), title: name))
            i += 1
        }
        return items
    }

    private func thumbnail(from image: UIImage, maxSide: CGFloat = 300) -> UIImage {
        let size = image.size
        let scale = min(maxSide / max(size.width, size.height), 1.0)
        if scale >= 1 { return image }
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        UIGraphicsBeginImageContextWithOptions(newSize, true, 0)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let result = UIGraphicsGetImageFromCurrentImageContext() ?? image
        UIGraphicsEndImageContext()
        return result
    }

    private func alert(_ msg: String) {
        let a = UIAlertController(title: "Сообщение", message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default))
        present(a, animated: true)
    }

    // TODO: - Действия (URL + дроп-зона)
    @objc private func addFromURL() { promptForURL() }

    @objc private func handleCollectionTap(_ gr: UITapGestureRecognizer) {
        let p = gr.location(in: collectionView)
        guard let ip = collectionView.indexPathForItem(at: p) else { return }
        if ip.item == data.count {
            // Меню дроп-зоны: Вставить/URL
            let ac = UIAlertController(title: "Добавить изображение", message: nil, preferredStyle: .actionSheet)
            ac.addAction(UIAlertAction(title: "Вставить из буфера", style: .default, handler: { [weak self] _ in
                self?.tryPasteFromPasteboardIfAvailable()
            }))
            ac.addAction(UIAlertAction(title: "Скачать по URL", style: .default, handler: { [weak self] _ in
                self?.promptForURL()
            }))
            ac.addAction(UIAlertAction(title: "Отмена", style: .cancel))
            present(ac, animated: true)
        }
    }

    private func promptForURL() {
        let ac = UIAlertController(title: "Загрузка по ссылке",
                                   message: "Вставь URL изображения (jpg/png)",
                                   preferredStyle: .alert)
        ac.addTextField { $0.placeholder = "https://..." }
        ac.addAction(UIAlertAction(title: "Отмена", style: .cancel))
        ac.addAction(UIAlertAction(title: "Скачать", style: .default, handler: { [weak self] _ in
            guard let text = ac.textFields?.first?.text, let url = URL(string: text) else { return }
            self?.downloadAndAppend(url)
        }))
        present(ac, animated: true)
    }

    private func downloadAndAppend(_ url: URL) {
        let idxNew = data.count
        data.append(.init(image: UIImage(systemName: "photo"),
                          source: .remote(url: url),
                          title: url.lastPathComponent))
        collectionView.insertItems(at: [IndexPath(item: idxNew, section: 0)])

        let task = DownloadTask(url: url, priority: URLSessionTask.defaultPriority)

        task.onProgress = { [weak self] p in
            guard let self = self else { return }
            if let cell = self.collectionView.cellForItem(at: IndexPath(item: idxNew, section: 0)) as? ImageCell {
                cell.showProgress(p) // тонкая полоска
            }
        }
        task.onFinish = { [weak self] r in
            guard let self = self else { return }
            switch r {
            case .success(let img):
                let thumb = self.thumbnail(from: img)
                self.data[idxNew].image = thumb
                if let cell = self.collectionView.cellForItem(at: IndexPath(item: idxNew, section: 0)) as? ImageCell {
                    cell.setThumbnail(thumb)
                    cell.showProgress(nil)
                }
            case .failure(let e):
                self.data.remove(at: idxNew)
                self.collectionView.deleteItems(at: [IndexPath(item: idxNew, section: 0)])
                self.alert("Ошибка загрузки: \(e.localizedDescription)")
            }
        }
        DownloadManager.shared.start(task)
    }

    // ==== Paste fallback (для симулятора/когда drag не сработал) ЧИСТО ДЛЯ ТЕСТА ====
    private func tryPasteFromPasteboardIfAvailable() {
        let pb = UIPasteboard.general
        if let img = pb.image {
            let thumb = thumbnail(from: img)
            data.append(.init(image: thumb, source: .dropped, title: "pasted"))
            collectionView.insertItems(at: [IndexPath(item: data.count - 1, section: 0)])
            return
        }
        if let str = pb.string, let url = URL(string: str),
           ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
            downloadAndAppend(url)
            return
        }
        alert("В буфере нет изображения или URL")
    }
}

// MARK: - DataSource/Delegate
extension GalleryViewController: UICollectionViewDataSource {
    func collectionView(_ cv: UICollectionView, numberOfItemsInSection section: Int) -> Int {
        data.count + 1  // +1 — дроп зона
    }

    func collectionView(_ cv: UICollectionView, cellForItemAt indexPath: IndexPath) -> UICollectionViewCell {
        if indexPath.item == data.count {
            return cv.dequeueReusableCell(withReuseIdentifier: AddDropCell.reuseID, for: indexPath)
        }
        let cell = cv.dequeueReusableCell(withReuseIdentifier: ImageCell.reuseID, for: indexPath) as! ImageCell
        cell.setThumbnail(data[indexPath.item].image)
        cell.showProgress(nil)
        return cell
    }

    func collectionView(_ cv: UICollectionView, didSelectItemAt indexPath: IndexPath) {
        guard indexPath.item < data.count else { promptForURL(); return }
        let item = data[indexPath.item]
        let detail = ImageDetailViewController()
        detail.hidesBottomBarWhenPushed = true

        switch item.source {
        case .local(let name):
            detail.image = UIImage(named: name) ?? data[indexPath.item].image
            pushOrPresent(detail)

        case .dropped:
            detail.image = data[indexPath.item].image
            pushOrPresent(detail)

        case .remote(let url):
            detail.image = data[indexPath.item].image
            pushOrPresent(detail)

            let t = DownloadTask(url: url, priority: URLSessionTask.highPriority)
            t.onProgress = { [weak detail] p in detail?.showProgress(p) }
            t.onFinish = { [weak self, weak detail] r in
                guard let self = self else { return }
                if case .success(let full) = r {
                    detail?.image = full
                    self.data[indexPath.item].image = self.thumbnail(from: full)
                    self.collectionView.reloadItems(at: [indexPath])
                }
            }
            DownloadManager.shared.deprioritizeAll(except: url)
            DownloadManager.shared.start(t)
        }
    }

    private func pushOrPresent(_ vc: UIViewController) {
        if let nav = navigationController {
            nav.pushViewController(vc, animated: true)
        } else {
            vc.modalPresentationStyle = .fullScreen
            present(vc, animated: true)
        }
    }
}

// MARK: - Drag & Drop (приём по всей коллекции)
extension GalleryViewController {
    func collectionView(_ collectionView: UICollectionView, canHandle session: UIDropSession) -> Bool {
        true // Safari в симуляторе капризен
    }

    func collectionView(_ collectionView: UICollectionView,
                        dropSessionDidUpdate session: UIDropSession,
                        withDestinationIndexPath destinationIndexPath: IndexPath?) -> UICollectionViewDropProposal {
        UICollectionViewDropProposal(operation: .copy)
    }

    func collectionView(_ collectionView: UICollectionView, performDropWith coordinator: UICollectionViewDropCoordinator) {
        for item in coordinator.items {
            let provider = item.dragItem.itemProvider

            // UIImage
            if provider.canLoadObject(ofClass: UIImage.self) {
                provider.loadObject(ofClass: UIImage.self) { [weak self] obj, _ in
                    guard let self = self, let img = obj as? UIImage else { return }
                    DispatchQueue.main.async {
                        let thumb = self.thumbnail(from: img)
                        self.data.append(.init(image: thumb, source: .dropped, title: "dropped"))
                        self.collectionView.insertItems(at: [IndexPath(item: self.data.count - 1, section: 0)])
                    }
                }
                continue
            }

            // Как URL
            if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.url.identifier, options: nil) { [weak self] obj, _ in
                    guard let self = self else { return }
                    if let url = (obj as? URL) ?? (obj as? NSURL as URL?) {
                        DispatchQueue.main.async { self.downloadAndAppend(url) }
                    }
                }
                continue
            }

            // Как любые image/* данные
            if let imageType = provider.registeredTypeIdentifiers.first(where: { $0.hasPrefix("public.image") || $0.hasPrefix("image/") }) {
                provider.loadDataRepresentation(forTypeIdentifier: imageType) { [weak self] data, _ in
                    guard let self = self, let data, let img = UIImage(data: data) else { return }
                    DispatchQueue.main.async {
                        let thumb = self.thumbnail(from: img)
                        self.data.append(.init(image: thumb, source: .dropped, title: "dropped"))
                        self.collectionView.insertItems(at: [IndexPath(item: self.data.count - 1, section: 0)])
                    }
                }
            }
        }
    }
}
