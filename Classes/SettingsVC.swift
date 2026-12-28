import UIKit

/// 設定画面
class SettingsVC: UITableViewController {
    private enum Section: Int, CaseIterable {
        case display, sets, info
    }

    private let timer: TimerModel
    private let onChange: () -> Void

    /// - Parameter onChange: 設定が変わったときに呼ばれる
    init(timer: TimerModel, onChange: @escaping () -> Void) {
        self.timer = timer
        self.onChange = onChange
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Settings", comment: "")
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(doneAction))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData() // セットの編集画面から戻ったとき
    }

    @objc private func doneAction() {
        dismiss(animated: true)
    }

    /// 使うセットを切り替える
    private func selectSet(_ index: Int) {
        guard timer.selectBellSet(index) else { return }
        tableView.reloadSections([Section.sets.rawValue], with: .none)
        onChange()
    }

    private func editSet(_ index: Int) {
        navigationController?.pushViewController(BellSetVC(timer: timer, index: index, onChange: onChange), animated: true)
    }

    // MARK: UITableViewDataSource

    override func numberOfSections(in tableView: UITableView) -> Int {
        Section.allCases.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .sets: return NSLocalizedString("Bell Sets", comment: "")
        case .display: return NSLocalizedString("Display", comment: "")
        case .info: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard Section(rawValue: section) == .sets else { return nil }
        return timer.timerRunning
                ? NSLocalizedString("You can't switch sets while the timer is running.", comment: "")
                : NSLocalizedString("Tap a circle to switch sets.", comment: "")
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        Section(rawValue: section) == .sets ? timer.bellSets.count + 1 : 1
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)
        var content = cell.defaultContentConfiguration()

        switch Section(rawValue: indexPath.section)! {
        case .sets where indexPath.row == timer.bellSets.count:
            content.text = NSLocalizedString("Add Set", comment: "")
            content.textProperties.color = .tintColor
            content.image = UIImage(systemName: "plus")

        case .sets:
            let set = timer.bellSets[indexPath.row]
            let isCurrent = indexPath.row == timer.currentSet
            content = .subtitleCell()
            content.text = set.name
            content.secondaryText = set.times.map { TimerModel.timeText($0) }.joined(separator: " / ")
            content.secondaryTextProperties.color = .secondaryLabel
            content.secondaryTextProperties.font = .preferredFont(forTextStyle: .subheadline)
            let cell = IconButtonCell(content: content, icon: isCurrent ? "checkmark.circle.fill" : "circle", isOn: isCurrent,
                    label: NSLocalizedString("Use this set", comment: "")) { [weak self] in
                self?.selectSet(indexPath.row)
            }
            cell.iconButton.isEnabled = !timer.timerRunning
            cell.accessoryType = .disclosureIndicator
            return cell

        case .display:
            content.text = NSLocalizedString("Show bell times on the main screen", comment: "")
            let toggle = UISwitch()
            toggle.isOn = timer.showsBellTimes
            toggle.addTarget(self, action: #selector(showsBellTimesChanged), for: .valueChanged)
            cell.accessoryView = toggle
            cell.selectionStyle = .none

        case .info:
            content.text = NSLocalizedString("Info", comment: "")
            cell.accessoryType = .disclosureIndicator
        }
        cell.contentConfiguration = content
        return cell
    }

    @objc private func showsBellTimesChanged(_ sender: UISwitch) {
        timer.showsBellTimes = sender.isOn
        onChange()
    }

    // MARK: UITableViewDelegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        switch Section(rawValue: indexPath.section)! {
        case .sets where indexPath.row == timer.bellSets.count:
            editSet(timer.addBellSet())
        case .sets:
            editSet(indexPath.row)
        case .display:
            break
        case .info:
            navigationController?.pushViewController(InfoVC(), animated: true)
        }
    }
}

/// 左端に押せるアイコンがある行。アイコン以外を押すと、行を選んだことになる
class IconButtonCell: UITableViewCell {
    let iconButton = UIButton(type: .system)

    init(content: UIListContentConfiguration, icon: String, isOn: Bool, label: String, action: @escaping () -> Void) {
        super.init(style: .default, reuseIdentifier: nil)

        iconButton.setImage(UIImage(systemName: icon), for: .normal)
        iconButton.tintColor = isOn ? .tintColor : .tertiaryLabel
        iconButton.accessibilityLabel = [content.text, label].compactMap { $0 }.joined(separator: ", ")
        if isOn {
            iconButton.accessibilityTraits.insert(.selected)
        }
        iconButton.addAction(UIAction { _ in action() }, for: .touchUpInside)

        var content = content
        content.directionalLayoutMargins.leading = 0
        let contentView = UIListContentView(configuration: content)

        for view in [iconButton, contentView] {
            view.translatesAutoresizingMaskIntoConstraints = false
            self.contentView.addSubview(view)
            view.topAnchor.constraint(equalTo: self.contentView.topAnchor).isActive = true
            view.bottomAnchor.constraint(equalTo: self.contentView.bottomAnchor).isActive = true
        }
        NSLayoutConstraint.activate([
            iconButton.leadingAnchor.constraint(equalTo: self.contentView.leadingAnchor),
            iconButton.widthAnchor.constraint(equalToConstant: 56),
            contentView.leadingAnchor.constraint(equalTo: iconButton.trailingAnchor),
            contentView.trailingAnchor.constraint(equalTo: self.contentView.trailingAnchor),
            contentView.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
        ])
        separatorInset.left = 56
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}
