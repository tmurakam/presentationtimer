import UIKit

/// 濃いグレーのカプセル型ボタン
final class CustomButton: UIButton {
    /// 文字とアイコンの色 (押せないときはグレーになる)
    private var contentColor = UIColor.white

    override func awakeFromNib() {
        super.awakeFromNib()

        var config = UIButton.Configuration.filled()
        config.cornerStyle = .capsule
        config.imagePadding = 4
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 4)
        config.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 15, weight: .semibold)
        configuration = config

        // 押せないときに iOS が独自の色に変えないよう、baseBackgroundColor などではなく直接指定する
        configurationUpdateHandler = { [weak self] button in
            let foreground = button.isEnabled ? (self?.contentColor ?? .white) : UIColor(white: 1, alpha: 0.35)
            let background: CGFloat = !button.isEnabled ? 0.12 : button.isHighlighted ? 0.35 : 0.2

            button.configuration?.background.backgroundColor = UIColor(white: background, alpha: 1)
            button.configuration?.background.backgroundColorTransformer = UIConfigurationColorTransformer { $0 }
            button.configuration?.imageColorTransformer = UIConfigurationColorTransformer { _ in foreground }
            button.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var attributes = attributes
                attributes.font = UIFont.systemFont(ofSize: 17, weight: .semibold)
                attributes.foregroundColor = foreground
                return attributes
            }
        }
    }

    /// タイトルと、その左に表示する SF Symbols のアイコン、色を設定する
    func setTitle(_ title: String, systemImage: String, color: UIColor) {
        contentColor = color
        setTitle(title, for: .normal)
        setImage(UIImage(systemName: systemImage), for: .normal)
        setNeedsUpdateConfiguration()
    }
}
