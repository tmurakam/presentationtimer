/*
 Presentation Timer for iOS
 
 Copyright (c) 2008-2026, Takuya Murakami, All rights reserved.
 
 Redistribution and use in source and binary forms, with or without
 modification, are permitted provided that the following conditions are
 met:
 
 1. Redistributions of source code must retain the above copyright notice,
 this list of conditions and the following disclaimer. 
 
 2. Redistributions in binary form must reproduce the above copyright
 notice, this list of conditions and the following disclaimer in the
 documentation and/or other materials provided with the distribution. 
 
 3. Neither the name of the project nor the names of its contributors
 may be used to endorse or promote products derived from this software
 without specific prior written permission. 
 
 THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS
 "AS IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT
 LIMITED TO, THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR
 A PARTICULAR PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR
 CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
 EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
 PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
 PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
 LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
 NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
 SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
 */

import UIKit

/// 情報画面
class InfoVC : UITableViewController {
    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    init() {
        super.init(nibName: "InfoView", bundle: nil)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        self.title = NSLocalizedString("Info", comment: "")
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self, action: #selector(doneAction))
    }

    @objc func doneAction() {
        self.navigationController?.dismiss(animated: true, completion: nil)
    }

    private func openSupportSite() {
        guard let url = URL(string: NSLocalizedString("HelpURL", comment: "web help url")) else { return }
        UIApplication.shared.open(url)
    }

    // MARK: UITableViewDataSource

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        return 1
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .default, reuseIdentifier: nil)

        var content = cell.defaultContentConfiguration()
        content.text = NSLocalizedString("Support site", comment: "")
        content.image = UIImage(systemName: "questionmark.circle")
        cell.contentConfiguration = content

        // アプリの外 (ブラウザ) で開くことを示す
        let external = UIImageView(image: UIImage(systemName: "arrow.up.right"))
        external.tintColor = .tertiaryLabel
        cell.accessoryView = external
        cell.accessibilityTraits = .link
        return cell
    }

    // MARK: UITableViewDelegate

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        openSupportSite()
    }

    /// アイコン、アプリ名、バージョン
    override func tableView(_ tableView: UITableView, viewForHeaderInSection section: Int) -> UIView? {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"

        let icon = UIImageView(image: UIImage(named: "bell80"))
        let name = makeLabel(NSLocalizedString("Presentation Timer", comment: ""), style: .title2, color: .label)
        let versionLabel = makeLabel(String(format: NSLocalizedString("Version %@", comment: ""), version),
                style: .subheadline, color: .secondaryLabel)

        let stack = UIStackView(arrangedSubviews: [icon, name, versionLabel])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 4
        stack.setCustomSpacing(12, after: icon)
        return wrap(stack, top: 16, bottom: 24)
    }

    override func tableView(_ tableView: UITableView, viewForFooterInSection section: Int) -> UIView? {
        return wrap(makeLabel("Copyright © 2008-2026, Takuya Murakami", style: .footnote, color: .secondaryLabel),
                top: 24, bottom: 16)
    }

    private func makeLabel(_ text: String, style: UIFont.TextStyle, color: UIColor) -> UILabel {
        let label = UILabel()
        label.text = text
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.textColor = color
        label.textAlignment = .center
        label.numberOfLines = 0
        return label
    }

    private func wrap(_ content: UIView, top: CGFloat, bottom: CGFloat) -> UIView {
        let view = UIView()
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: view.topAnchor, constant: top),
            content.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -bottom),
            content.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])
        return view
    }
}
