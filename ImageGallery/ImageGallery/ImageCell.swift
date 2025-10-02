import UIKit

// ==================== ЯЧЕЙКА ПРЕВЬЮ С ТОНКОЙ ПОЛОСКОЙ ПРОГРЕССА ====================

final class ImageCell: UICollectionViewCell {
    static let reuseID = "ImageCell"

    let imageView = UIImageView()
    private let progress = UIProgressView(progressViewStyle: .bar)

    override init(frame: CGRect) {
        super.init(frame: frame)

        contentView.backgroundColor = .secondarySystemBackground
        layer.cornerRadius = 12; layer.masksToBounds = true

        imageView.contentMode = .scaleAspectFill
        imageView.clipsToBounds = true
        imageView.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(imageView)

        progress.translatesAutoresizingMaskIntoConstraints = false
        progress.isHidden = true
        contentView.addSubview(progress)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: contentView.topAnchor),
            imageView.leftAnchor.constraint(equalTo: contentView.leftAnchor),
            imageView.rightAnchor.constraint(equalTo: contentView.rightAnchor),
            imageView.bottomAnchor.constraint(equalTo: contentView.bottomAnchor),

            progress.leftAnchor.constraint(equalTo: contentView.leftAnchor, constant: 6),
            progress.rightAnchor.constraint(equalTo: contentView.rightAnchor, constant: -6),
            progress.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -6),
            progress.heightAnchor.constraint(equalToConstant: 3)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func setThumbnail(_ img: UIImage?) { imageView.image = img }
    func showProgress(_ p: Double?) {
        if let p = p {
            progress.isHidden = false
            progress.progress = Float(max(0, min(1, p)))
        } else {
            progress.isHidden = true
        }
    }
}
