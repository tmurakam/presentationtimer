import UIKit

/// 明るいグレーのカプセル型ボタン
final class CustomButton: UIButton {
    override func awakeFromNib() {
        super.awakeFromNib()

        var config = UIButton.Configuration.filled()
        config.cornerStyle = .capsule
        config.imagePadding = 5
        config.contentInsets = NSDirectionalEdgeInsets(top: 0, leading: 6, bottom: 0, trailing: 6)
        config.preferredSymbolConfigurationForImage = UIImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        configuration = config

        // 押せないときに iOS が独自の色に変えないよう、baseBackgroundColor などではなく直接指定する
        configurationUpdateHandler = { button in
            let foreground = UIColor(white: 0, alpha: button.isEnabled ? 1 : 0.4)
            let background: CGFloat = !button.isEnabled ? 0.4 : button.isHighlighted ? 0.6 : 0.8

            button.configuration?.background.backgroundColor = UIColor(white: background, alpha: 1)
            button.configuration?.background.backgroundColorTransformer = UIConfigurationColorTransformer { $0 }
            button.configuration?.imageColorTransformer = UIConfigurationColorTransformer { _ in foreground }
            button.configuration?.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
                var attributes = attributes
                attributes.font = UIFont.systemFont(ofSize: 15, weight: .semibold)
                attributes.foregroundColor = foreground
                return attributes
            }
        }
    }

    /// タイトルと、その左に表示する SF Symbols のアイコンを設定する
    func setTitle(_ title: String, systemImage: String) {
        setTitle(title, for: .normal)
        setImage(UIImage(systemName: systemImage), for: .normal)
    }
}
