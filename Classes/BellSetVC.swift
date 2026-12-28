import UIKit

/// ベルのセットの編集画面
class BellSetVC: UITableViewController, TimePickerViewDelegate, UITextFieldDelegate {
    private enum Section: Int {
        case name, times, delete
    }

    private let timer: TimerModel
    private let index: Int
    private let onChange: () -> Void

    /// 時刻を設定中のベル (0〜2)
    private var editingBell = 0
    private var isDeleted = false

    let nameField = UITextField()

    init(timer: TimerModel, index: Int, onChange: @escaping () -> Void) {
        self.timer = timer
        self.index = index
        self.onChange = onChange
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = NSLocalizedString("Edit Set", comment: "")

        nameField.text = timer.bellSets[index].name
        nameField.placeholder = nameField.text
        nameField.font = .preferredFont(forTextStyle: .body)
        nameField.adjustsFontForContentSizeCategory = true
        nameField.clearButtonMode = .whileEditing
        nameField.returnKeyType = .done
        nameField.accessibilityLabel = NSLocalizedString("Name", comment: "")
        nameField.delegate = self
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        saveName()
    }

    /// 名前を保存する。空なら元の名前のままにする
    private func saveName() {
        guard !isDeleted else { return }
        let name = (nameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            nameField.text = timer.bellSets[index].name
            return
        }
        guard name != timer.bellSets[index].name else { return }
        timer.updateBellSet(index) { $0.name = name }
        onChange()
    }

    // MARK: UITextFieldDelegate

    func textFieldShouldReturn(_ textField: UITextField) -> Bool {
        textField.resignFirstResponder()
        return true
    }

    func textFieldDidEndEditing(_ textField: UITextField) {
        saveName()
    }

    // MARK: UITableViewDataSource

    override func numberOfSections(in tableView: UITableView) -> Int {
        timer.canRemoveBellSet(index) ? 3 : 2
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch Section(rawValue: section)! {
        case .name: return NSLocalizedString("Name", comment: "")
        case .times: return NSLocalizedString("Bell Times", comment: "")
        case .delete: return nil
        }
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        guard Section(rawValue: section) == .times else { return nil }
        return NSLocalizedString("Tap a flag to set the presentation end time.", comment: "")
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        Section(rawValue: section) == .times ? NUM_BELLS : 1
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)

        switch Section(rawValue: indexPath.section)! {
        case .name:
            cell.selectionStyle = .none
            nameField.translatesAutoresizingMaskIntoConstraints = false
            cell.contentView.addSubview(nameField)
            let margins = cell.contentView.layoutMarginsGuide
            NSLayoutConstraint.activate([
                nameField.leadingAnchor.constraint(equalTo: margins.leadingAnchor),
                nameField.trailingAnchor.constraint(equalTo: margins.trailingAnchor),
                nameField.topAnchor.constraint(equalTo: cell.contentView.topAnchor),
                nameField.bottomAnchor.constraint(equalTo: cell.contentView.bottomAnchor),
                nameField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44)
            ])

        case .times:
            let set = timer.bellSets[index]
            var content = UIListContentConfiguration.valueCell()
            content.text = String(format: NSLocalizedString("Bell %d", comment: ""), indexPath.row + 1)
            content.secondaryText = TimerModel.timeText(set.times[indexPath.row])
            let isTarget = set.target == indexPath.row + 1
            let cell = IconButtonCell(content: content, icon: isTarget ? "flag.fill" : "flag", isOn: isTarget,
                    label: NSLocalizedString("Use as presentation end time", comment: "")) { [weak self] in
                self?.setTarget(indexPath.row)
            }
            cell.accessoryType = .disclosureIndicator
            return cell

        case .delete:
            var content = cell.defaultContentConfiguration()
            content.text = NSLocalizedString("Delete Set", comment: "")
            content.textProperties.color = .systemRed
            cell.contentConfiguration = content
        }
        return cell
    }

    /// プレゼン終了時間を、そのベルに移す
    private func setTarget(_ bell: Int) {
        timer.updateBellSet(index) { $0.target = bell + 1 }
        tableView.reloadSections([Section.times.rawValue], with: .none)
        onChange()
    }

    // MARK: UITableViewDelegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)

        switch Section(rawValue: indexPath.section)! {
        case .name:
            nameField.becomeFirstResponder()
        case .times:
            nameField.resignFirstResponder()
            let nv = UINavigationController(rootViewController: makeTimePicker(indexPath.row))
            nv.modalPresentationStyle = .formSheet
            present(nv, animated: true)
        case .delete:
            confirmDelete(from: tableView.cellForRow(at: indexPath))
        }
    }

    /// ベルの時刻設定画面を作る
    func makeTimePicker(_ bell: Int) -> TimePickerViewController {
        editingBell = bell
        let set = timer.bellSets[index]
        let vc = TimePickerViewController()
        vc.delegate = self
        vc.seconds = set.times[bell]
        return vc
    }

    private func confirmDelete(from cell: UIView?) {
        let alert = UIAlertController(title: nil, message: timer.bellSets[index].name, preferredStyle: .actionSheet)
        alert.addAction(UIAlertAction(title: NSLocalizedString("Delete Set", comment: ""), style: .destructive) { [weak self] _ in
            self?.deleteSet()
        })
        alert.addAction(UIAlertAction(title: NSLocalizedString("Cancel", comment: ""), style: .cancel))
        alert.popoverPresentationController?.sourceView = cell ?? view
        alert.popoverPresentationController?.sourceRect = (cell ?? view).bounds
        present(alert, animated: true)
    }

    func deleteSet() {
        guard timer.removeBellSet(index) else { return }
        isDeleted = true
        onChange()
        navigationController?.popViewController(animated: true)
    }

    // MARK: TimePickerViewDelegate

    func timePickerViewSetTime(_ seconds: Int) {
        timer.updateBellSet(index) { $0.times[editingBell] = seconds }
        tableView.reloadData()
        onChange()
    }
}
