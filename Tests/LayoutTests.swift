import XCTest
@testable import PresentationTimer

/// ウィンドウサイズごとの表示の確認
final class LayoutTests: XCTestCase {
    private var window: UIWindow!

    override func tearDown() {
        window?.isHidden = true
        window = nil
        super.tearDown()
    }

    private func show(_ vc: UIViewController, _ width: CGFloat, _ height: CGFloat,
                      _ horizontal: UIUserInterfaceSizeClass, _ vertical: UIUserInterfaceSizeClass) throws {
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        window?.isHidden = true
        window = UIWindow(windowScene: scene)
        let parent = UIViewController()
        window.rootViewController = parent
        window.isHidden = false

        parent.addChild(vc)
        parent.setOverrideTraitCollection(UITraitCollection(traitsFrom: [
            UITraitCollection(horizontalSizeClass: horizontal),
            UITraitCollection(verticalSizeClass: vertical)
        ]), forChild: vc)
        vc.view.autoresizingMask = []
        // テストを実行する端末のステータスバーなどの余白を受けないよう、画面の上端から離して置く
        vc.view.frame = CGRect(x: 0, y: 200, width: width, height: height)
        parent.view.addSubview(vc.view)
        vc.didMove(toParent: parent)
        vc.view.layoutIfNeeded()

    }

    private func showMain(_ width: CGFloat, _ height: CGFloat, _ horizontal: UIUserInterfaceSizeClass,
                          _ vertical: UIUserInterfaceSizeClass, _ model: TimerModel,
                          _ insets: UIEdgeInsets = .zero) throws -> PresentationTimerViewController {
        let vc = PresentationTimerViewController(nibName: "PresentationTimerViewController", bundle: nil)
        vc.mTimer = model
        vc.additionalSafeAreaInsets = insets
        try show(vc, width, height, horizontal, vertical)
        return vc
    }

    private func withModel(_ body: (TimerModel) throws -> Void) rethrows {
        let suite = "LayoutTests"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defer { defaults.removePersistentDomain(forName: suite) }
        try body(TimerModel(defaults: defaults))
    }

    /// ベルの時刻が、数字にもボタンにも重ならず、全部見えること。場所がなければ隠れること
    func testBellTimesFitBetweenTheDigitsAndTheButtons() throws {
        let landscape = UIEdgeInsets(top: 0, left: 62, bottom: 20, right: 62)
        let cases: [(CGFloat, CGFloat, UIUserInterfaceSizeClass, UIUserInterfaceSizeClass, UIEdgeInsets, Bool?)] = [
            (820, 1180, .regular, .regular, .zero, true), (1180, 820, .regular, .regular, .zero, true),
            (402, 874, .compact, .regular, .zero, true), (320, 568, .compact, .regular, .zero, true),
            (874, 402, .compact, .compact, landscape, nil), (667, 375, .compact, .compact, .zero, nil),
            (568, 320, .compact, .compact, .zero, nil), (820, 360, .regular, .regular, .zero, false)]
        try withModel { model in
            let index = model.addBellSet()
            model.updateBellSet(index) {
                $0.name = "とても長い名前のセット Very long name of a set"
                $0.times = [3600, 2 * 3600, 9 * 3600 + 59 * 60 + 59]
            }
            for selected in [0, index] {
                model.selectBellSet(selected)
                for (width, height, horizontal, vertical, insets, isShown) in cases {
                    let name = "summary\(selected)-\(Int(width))x\(Int(height))"
                    let vc = try showMain(width, height, horizontal, vertical, model, insets)
                    let summary = vc.summaryButton
                    attach(vc.view, name)
                    if let isShown = isShown {
                        XCTAssertEqual(!summary.isHidden, isShown, name)
                    }
                    if (summary.isHidden) { continue }

                    let label = try XCTUnwrap(vc.timeLabel)
                    let digits = label.convert(try XCTUnwrap(drawnRect(of: label)), to: vc.view)
                    XCTAssertGreaterThanOrEqual(summary.frame.minY, digits.maxY - 3, name)
                    XCTAssertLessThanOrEqual(summary.frame.maxY, try XCTUnwrap(vc.bellButton).frame.minY, name)

                    // 縮小できる範囲 (0.6 倍) で全部入ること
                    let title = try XCTUnwrap(summary.attributedTitle(for: .normal))
                    XCTAssertLessThanOrEqual(title.size().width * 0.6, summary.bounds.width, name)
                    for time in model.bellSets[selected].times {
                        XCTAssertTrue(title.string.contains(TimerModel.timeText(time)), name)
                    }
                }
            }
        }
    }

    /// ベルの時刻を表示しても、数字の大きさと位置が変わらないこと
    func testBellTimesDoNotChangeTheDigits() throws {
        try withModel { model in
            for (width, height, vertical) in [(402, 874, .regular), (874, 402, .compact)] as [(CGFloat, CGFloat, UIUserInterfaceSizeClass)] {
                let fonts = try [true, false].map { shows -> (UIFont, CGRect) in
                    model.showsBellTimes = shows
                    let vc = try showMain(width, height, .compact, vertical, model)
                    if (!shows) { XCTAssertTrue(vc.summaryButton.isHidden) }
                    let label = try XCTUnwrap(vc.timeLabel)
                    let font = label.attributedText?.attribute(.font, at: 0, effectiveRange: nil) as? UIFont
                    return (try XCTUnwrap(font), label.frame)
                }
                XCTAssertEqual(fonts[0].0, fonts[1].0)
                XCTAssertEqual(fonts[0].1, fonts[1].1)
            }
        }
    }

    func testSettingsScreens() throws {
        try withModel { model in
            _ = model.addBellSet()
            for (width, height, horizontal, vertical) in [(402, 874, .compact, .regular), (320, 568, .compact, .regular),
                    (580, 700, .regular, .regular)] as [(CGFloat, CGFloat, UIUserInterfaceSizeClass, UIUserInterfaceSizeClass)] {
                for vc in [SettingsVC(timer: model) {}, BellSetVC(timer: model, index: 1) {}] {
                    let nv = UINavigationController(rootViewController: vc)
                    try show(nv, width, height, horizontal, vertical)
                    XCTAssertEqual(vc.tableView.numberOfSections, 3)
                    attach(nv.view, "\(type(of: vc))-\(Int(width))x\(Int(height))")
                }
            }
        }
    }

    func testInfoScreenDoesNotOverlap() throws {
        let sizes: [(CGFloat, CGFloat, UIUserInterfaceSizeClass, UIUserInterfaceSizeClass)] = [
            (820, 1180, .regular, .regular), (700, 450, .regular, .regular), (580, 485, .compact, .regular),
            (402, 874, .compact, .regular), (874, 402, .compact, .compact)]
        for (width, height, horizontal, vertical) in sizes {
            let info = InfoVC()
            try show(UINavigationController(rootViewController: info), width, height, horizontal, vertical)

            let table = try XCTUnwrap(info.tableView)
            table.layoutIfNeeded()
            let header = table.rectForHeader(inSection: 0), row = table.rectForRow(at: IndexPath(row: 0, section: 0))
            XCTAssertGreaterThan(header.height, 120, "\(width)x\(height)")
            XCTAssertGreaterThanOrEqual(row.minY, header.maxY, "\(width)x\(height)")
            XCTAssertGreaterThanOrEqual(table.rectForFooter(inSection: 0).minY, row.maxY, "\(width)x\(height)")
            let root = try XCTUnwrap(info.navigationController?.view)
            attach(root, "info-\(Int(width))x\(Int(height))")
        }
    }

    /// 時刻設定を開いたまま幅を変えても、単位が対応する数字の右に並ぶこと
    func testPickerUnitsFollowTheDigitsAfterResize() throws {
        for (from, to) in [(580, 380), (380, 580), (820, 320), (402, 874)] as [(CGFloat, CGFloat)] {
            let vc = TimePickerViewController()
            vc.seconds = 1 * 3600 + 20 * 60 + 30
            try show(vc, from, 600, .compact, .regular)
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
            try checkUnits(vc, "\(from)")

            vc.view.frame.size.width = to
            vc.view.layoutIfNeeded()
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))
            try checkUnits(vc, "\(from) -> \(to)")

            attach(vc.view, "picker-\(Int(from))-\(Int(to))")
        }
    }

    /// 端に時計やボタンが縦に並ぶ画面 (iPhone Duo の外側など) で、時刻の選択がそれらに重ならないこと
    func testPickerStaysInsideTheSafeArea() throws {
        let vc = TimePickerViewController()
        vc.seconds = 1 * 3600 + 20 * 60 + 30
        vc.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 84)
        try show(vc, 466, 600, .compact, .regular)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.3))

        let picker = try XCTUnwrap(vc.mPickerView)
        XCTAssertEqual(picker.frame.minX, 0)
        XCTAssertEqual(picker.frame.maxX, 466 - 84)
        try checkUnits(vc, "safe area")
        attach(vc.view, "picker-safe-area")
    }

    /// ベルの時刻に 0 秒を設定できないこと
    func testPickerDoesNotAllowZero() throws {
        final class Delegate: TimePickerViewDelegate {
            var seconds: [Int] = []
            func timePickerViewSetTime(_ seconds: Int) { self.seconds.append(seconds) }
        }
        let delegate = Delegate()
        let vc = TimePickerViewController()
        vc.delegate = delegate
        vc.seconds = 60
        try show(vc, 402, 600, .compact, .regular)
        let picker = try XCTUnwrap(vc.mPickerView)

        // 止まる前に完了を押した場合
        picker.selectRow(0, inComponent: 1, animated: false)
        vc.onDone()

        // 0:00:00 で止まった場合
        vc.pickerView(picker, didSelectRow: 0, inComponent: 1)
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.5))
        XCTAssertEqual((0..<3).map { picker.selectedRow(inComponent: $0) }, [0, 0, 1])

        // 0 秒以外はそのまま
        picker.selectRow(2, inComponent: 1, animated: false)
        picker.selectRow(0, inComponent: 2, animated: false)
        vc.pickerView(picker, didSelectRow: 0, inComponent: 2)
        vc.onDone()
        XCTAssertEqual(delegate.seconds, [1, 120])
    }

    private func checkUnits(_ vc: TimePickerViewController, _ message: String) throws {
        let picker = try XCTUnwrap(vc.mPickerView)
        XCTAssertEqual((0..<3).map { picker.selectedRow(inComponent: $0) }, [1, 20, 30], message)

        for (i, title) in ["hour", "min", "sec"].enumerated() {
            let units = picker.subviews.compactMap { $0 as? UILabel }.filter { $0.text == NSLocalizedString(title, comment: "") }
            XCTAssertEqual(units.count, 1, message)
            let unit = try XCTUnwrap(units.first)
            let row = picker.selectedRow(inComponent: i)
            let digit = try XCTUnwrap(picker.view(forRow: row, forComponent: i) as? UILabel)
            let digitFrame = digit.convert(digit.bounds, to: picker)

            let gap = unit.frame.minX - (digitFrame.minX + digit.intrinsicContentSize.width)
            XCTAssertGreaterThanOrEqual(gap, 0, "\(message) \(title)")
            XCTAssertLessThan(gap, 40, "\(message) \(title)")
            XCTAssertLessThanOrEqual(unit.frame.minX + unit.intrinsicContentSize.width, picker.bounds.maxX, "\(message) \(title)")
        }
    }

    /// 動作中・停止中とも、文字とアイコンがボタンに収まり、ボタンが時刻の数字に重ならないこと
    func testMainButtonsFitTheirContents() throws {
        let sizes: [(CGFloat, CGFloat, UIUserInterfaceSizeClass, UIUserInterfaceSizeClass)] = [
            (820, 1180, .regular, .regular), (402, 874, .compact, .regular),
            (320, 568, .compact, .regular), (700, 900, .regular, .regular),
            (874, 402, .compact, .compact), (667, 375, .compact, .compact), (568, 320, .compact, .compact)]
        for (width, height, horizontal, vertical) in sizes {
            let vc = PresentationTimerViewController(nibName: "PresentationTimerViewController", bundle: nil)
            if (width == 874) {
                // ホームボタンのない iPhone の横向きは、左右と下に余白がある
                vc.additionalSafeAreaInsets = UIEdgeInsets(top: 0, left: 62, bottom: 20, right: 62)
            }
            try show(vc, width, height, horizontal, vertical)
            let start = try XCTUnwrap(vc.startStopButton)
            let reset = try XCTUnwrap(vc.resetButton)

            try checkMainButtons(vc, "stopped-\(Int(width))x\(Int(height))")
            XCTAssertTrue(reset.isEnabled)
            let startTitle = start.title(for: .normal)

            vc.startStopTimer(self)
            try checkMainButtons(vc, "running-\(Int(width))x\(Int(height))")
            XCTAssertFalse(reset.isEnabled)
            XCTAssertNotEqual(start.title(for: .normal), startTitle)

            vc.startStopTimer(self)
            XCTAssertTrue(reset.isEnabled)
            XCTAssertEqual(start.title(for: .normal), startTitle)
        }
    }

    /// 数字が横幅いっぱいに表示され、ボタンに重ならないこと (実際に描画して測る)
    func testDigitsFillTheWidth() throws {
        let landscape = UIEdgeInsets(top: 0, left: 62, bottom: 20, right: 62)
        let cases: [(CGFloat, CGFloat, UIUserInterfaceSizeClass, UIUserInterfaceSizeClass, UIEdgeInsets)] = [
            (402, 874, .compact, .regular, .zero), (320, 568, .compact, .regular, .zero),
            (874, 402, .compact, .compact, landscape), (956, 440, .regular, .compact, landscape),
            (667, 375, .compact, .compact, .zero), (568, 320, .compact, .compact, .zero),
            (820, 1180, .regular, .regular, .zero), (1180, 820, .regular, .regular, .zero),
            (1376, 1032, .regular, .regular, .zero)]
        for (width, height, horizontal, vertical, insets) in cases {
            let name = "digits-\(Int(width))x\(Int(height))"
            let vc = PresentationTimerViewController(nibName: "PresentationTimerViewController", bundle: nil)
            vc.additionalSafeAreaInsets = insets
            try show(vc, width, height, horizontal, vertical)
            XCTAssertEqual(vc.view.safeAreaInsets.top, insets.top, name)
            let label = try XCTUnwrap(vc.timeLabel)

            let digits = label.convert(try XCTUnwrap(drawnRect(of: label)), to: vc.view)
            XCTAssertGreaterThan(digits.width, label.bounds.width * 0.95, name)

            // "00:00" の中央の列にはコロンだけがある
            let colon = try XCTUnwrap(drawnRect(of: label, column: Int(label.bounds.midX)))
            let all = try XCTUnwrap(drawnRect(of: label))
            XCTAssertLessThan(colon.height, all.height * 0.9, name)
            XCTAssertEqual(colon.midY, all.midY, accuracy: 2, name)
            XCTAssertGreaterThanOrEqual(digits.minY, 0, name)
            XCTAssertLessThanOrEqual(digits.maxY, try XCTUnwrap(vc.bellButton).frame.minY, name)
            attach(vc.view, name)
        }
    }

    /// 1 時間を超えて桁が増えても、数字が横幅に収まること
    func testDigitsFitAfterOneHour() throws {
        for (width, height, vertical) in [(402, 874, .regular), (667, 375, .compact)] as [(CGFloat, CGFloat, UIUserInterfaceSizeClass)] {
            let name = "hour-\(Int(width))x\(Int(height))"
            var now: TimeInterval = 0
            let vc = PresentationTimerViewController(nibName: "PresentationTimerViewController", bundle: nil)
            vc.mTimer = TimerModel(clock: { now })
            (0..<NUM_BELLS).forEach { vc.mTimer.setBellTime(9 * 3600, index: $0) } // 白いまま測る
            try show(vc, width, height, .compact, vertical)

            vc.mTimer.startTimer()
            now = 3600 + 5 * 60 + 38
            vc.mTimer.stopTimer()
            vc.updateTimeLabel()
            vc.view.layoutIfNeeded()

            let label = try XCTUnwrap(vc.timeLabel)
            XCTAssertEqual(label.text, "1:05:38")
            let digits = label.convert(try XCTUnwrap(drawnRect(of: label)), to: vc.view)
            XCTAssertGreaterThan(digits.width, width * 0.93, name)
            XCTAssertGreaterThan(digits.minX, 0, name)
            XCTAssertLessThan(digits.maxX, width, name)
            attach(vc.view, name)
        }
    }

    /// ビューの中 (column を指定した場合はその列だけ) で明るく描かれている範囲
    private func drawnRect(of view: UIView, column: Int? = nil) throws -> CGRect? {
        let width = Int(view.bounds.width), height = Int(view.bounds.height)
        var pixels = [UInt8](repeating: 0, count: width * height)
        let drawn: Bool = pixels.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
                    bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return false }
            context.translateBy(x: 0, y: CGFloat(height))
            context.scaleBy(x: 1, y: -1)
            view.layer.render(in: context)
            return true
        }
        XCTAssertTrue(drawn)
        let bright = pixels.indices.filter { pixels[$0] > 128 && (column == nil || $0 % width == column) }
        guard let minX = bright.map({ $0 % width }).min(), let maxX = bright.map({ $0 % width }).max(),
              let first = bright.first, let last = bright.last else { return nil }
        return CGRect(x: minX, y: first / width, width: maxX - minX + 1, height: last / width - first / width + 1)
    }

    private func checkMainButtons(_ vc: PresentationTimerViewController, _ name: String) throws {
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.2))
        vc.view.layoutIfNeeded()
        for button in try [XCTUnwrap(vc.startStopButton), XCTUnwrap(vc.bellButton), XCTUnwrap(vc.resetButton)] {
            XCTAssertLessThanOrEqual(button.intrinsicContentSize.width, button.bounds.width, name)
            for content in [button.imageView, button.titleLabel].compactMap({ $0 }) where !content.bounds.isEmpty {
                XCTAssertTrue(button.bounds.contains(content.convert(content.bounds, to: button)), name)
            }
            XCTAssertTrue(vc.view.bounds.contains(button.convert(button.bounds, to: vc.view)), name)
        }

        // 設定ボタンと時刻の数字に重ならないこと
        let settings = try XCTUnwrap(vc.settingsButton)
        XCTAssertNotNil(settings.image(for: .normal))
        XCTAssertFalse(settings.frame.intersects(try XCTUnwrap(vc.resetButton).frame), name)
        let label = try XCTUnwrap(vc.timeLabel)
        let digits = label.convert(try XCTUnwrap(drawnRect(of: label)), to: vc.view)
        XCTAssertLessThanOrEqual(digits.maxY, try XCTUnwrap(vc.bellButton).frame.minY, name)
        XCTAssertFalse(settings.frame.intersects(digits), name)
        XCTAssertTrue(vc.view.bounds.contains(settings.frame), name)
        XCTAssertGreaterThan(settings.frame.minX, vc.view.bounds.midX, name)
        XCTAssertEqual(settings.frame.midY < digits.minY, vc.view.bounds.height > vc.view.bounds.width, name)
        attach(vc.view, name)
    }

    private func attach(_ view: UIView, _ name: String) {
        let shot = XCTAttachment(image: UIGraphicsImageRenderer(bounds: view.bounds).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        })
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

/// 時刻の表示と、時刻設定画面の操作の確認
final class ScreenTests: XCTestCase {
    private let suiteName = "ScreenTests"
    private var defaults: UserDefaults!
    private var now: TimeInterval = 0
    private var vc: PresentationTimerViewController!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        now = 0
        vc = PresentationTimerViewController(nibName: "PresentationTimerViewController", bundle: nil)
        vc.mTimer = TimerModel(clock: { [unowned self] in self.now }, defaults: defaults)
        for (i, time) in [10, 20, 30].enumerated() {
            vc.mTimer.setBellTime(time, index: i)
        }
        vc.mTimer.saveDefaults()
        vc.loadViewIfNeeded()
    }

    override func tearDown() {
        vc.mTimer.stopTimer()
        vc = nil
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    /// 経過時間を進めて、表示されている文字を返す
    private func text(at seconds: TimeInterval) -> String? {
        now = seconds
        vc.updateTimeLabel()
        return vc.timeLabel?.text
    }

    func testCountdown() {
        vc.mTimer.startTimer()
        XCTAssertEqual(text(at: 5), "00:05")

        // 終了時間 (初期値は 2 つ目のベル) までの残り。過ぎた後は、過ぎた時間
        vc.invertCountDown()
        XCTAssertEqual(text(at: 5), "00:15")
        XCTAssertEqual(text(at: 20), "00:00")
        XCTAssertEqual(text(at: 23), "00:03")

        vc.mTimer.countDownTarget = 3
        XCTAssertEqual(text(at: 23), "00:07")

        vc.invertCountDown()
        XCTAssertEqual(text(at: 23), "00:23")
    }

    /// ベルの時刻ちょうどから、数字がそのベルの色になること。残り時間の表示でも同じ
    func testDigitsChangeColorAtEachBell() {
        vc.mTimer.startTimer()
        for countdown in [false, true] {
            vc.mIsCountDown = countdown
            for (time, color) in [(0, vc.mColor0), (9, vc.mColor0), (10, vc.mColor1), (19, vc.mColor1),
                                  (20, vc.mColor2), (29, vc.mColor2), (30, vc.mColor3), (99, vc.mColor3)] {
                _ = text(at: TimeInterval(time))
                XCTAssertEqual(vc.timeLabel?.textColor, color, "\(time) \(countdown)")
            }
        }
        // ベルの時刻の表示も同じ色
        vc.view.frame = CGRect(x: 0, y: 0, width: 402, height: 874)
        vc.view.layoutIfNeeded()
        let title = vc.summaryButton.attributedTitle(for: .normal)
        for (time, color) in [("00:10", vc.mColor1), ("00:20", vc.mColor2), ("00:30", vc.mColor3)] {
            let range = ((title?.string ?? "") as NSString).range(of: time)
            guard range.length > 0 else { XCTFail(time); continue }
            XCTAssertEqual(title?.attribute(.foregroundColor, at: range.location, effectiveRange: nil) as? UIColor, color)
        }
    }

    /// 1 つ目のベルの時刻設定を開き、1:02:03 を選んだ状態にする
    private lazy var editor = BellSetVC(timer: vc.mTimer, index: 0) { [unowned self] in self.changes += 1 }
    private var changes = 0

    private func editFirstBell() throws -> TimePickerViewController {
        let picker = editor.makeTimePicker(0)
        picker.loadViewIfNeeded()
        for (component, row) in [1, 2, 3].enumerated() {
            try XCTUnwrap(picker.mPickerView).selectRow(row, inComponent: component, animated: false)
        }
        return picker
    }

    private func checkSettings(_ times: [Int], _ target: Int, line: UInt = #line) {
        for model in [vc.mTimer, TimerModel(defaults: defaults)] { // 今の値と、保存された値
            XCTAssertEqual((0..<NUM_BELLS).map { model.bellTime($0) }, times, line: line)
            XCTAssertEqual(model.countDownTarget, target, line: line)
        }
    }

    func testDoneSavesSettings() throws {
        try editFirstBell().onDone()
        checkSettings([3723, 20, 30], 2)
        XCTAssertGreaterThan(changes, 0)
    }

    func testCancelKeepsSettings() throws {
        try editFirstBell().onCancel()
        checkSettings([10, 20, 30], 2)
        XCTAssertEqual(changes, 0)
    }

    /// 名前を変えて画面を閉じると保存されること。空にした場合は元の名前のまま
    func testRenameSet() {
        editor.loadViewIfNeeded()
        editor.nameField.text = "  学会  "
        editor.viewWillDisappear(false)
        XCTAssertEqual(TimerModel(defaults: defaults).bellSets[0].name, "学会")

        editor.nameField.text = " "
        editor.viewWillDisappear(false)
        XCTAssertEqual(TimerModel(defaults: defaults).bellSets[0].name, "学会")
    }

    /// 設定画面の丸を押すとセットが切り替わり、動作中は切り替わらないこと
    func testSwitchSetsOnSettingsScreen() throws {
        _ = vc.mTimer.addBellSet()
        var changes = 0
        let settings = SettingsVC(timer: vc.mTimer) { changes += 1 }
        settings.loadViewIfNeeded()
        func circle(_ row: Int) throws -> UIButton {
            let cell = settings.tableView(settings.tableView, cellForRowAt: IndexPath(row: row, section: 0))
            return try XCTUnwrap(cell as? IconButtonCell).iconButton
        }
        try circle(1).sendActions(for: .touchUpInside)
        checkSettings([780, 900, 1200], 2)
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(try (0..<2).map { try circle($0).accessibilityTraits.contains(.selected) }, [false, true])

        vc.mTimer.startTimer()
        XCTAssertFalse(try circle(0).isEnabled)
        try circle(0).sendActions(for: .touchUpInside)
        checkSettings([780, 900, 1200], 2)
        XCTAssertEqual(changes, 1)
    }

    /// 設定画面の行を押すと、使うセットは変わらず、そのセットの編集画面が開くこと
    func testTapSetToEdit() throws {
        _ = vc.mTimer.addBellSet()
        vc.mTimer.updateBellSet(1) { $0.name = "練習" }
        let settings = SettingsVC(timer: vc.mTimer) {}
        let nv = UINavigationController(rootViewController: settings)
        // iOS 17 では、表示していない画面への移動は反映されないので、ウィンドウに表示する
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: scene)
        window.rootViewController = nv
        window.isHidden = false
        defer { window.isHidden = true }
        window.layoutIfNeeded()
        settings.tableView(settings.tableView, didSelectRowAt: IndexPath(row: 1, section: 0))
        RunLoop.current.run(until: Date(timeIntervalSinceNow: 1))
        let editor = try XCTUnwrap(nv.viewControllers.last as? BellSetVC)
        editor.loadViewIfNeeded()
        XCTAssertEqual(editor.nameField.text, "練習")
        XCTAssertEqual(vc.mTimer.currentSet, 0)
    }

    /// 旗を押すと、プレゼン終了時間がそのベルに移ること
    func testTapFlagToSetEndTime() throws {
        func flags() throws -> [UIButton] {
            try (0..<NUM_BELLS).map { row in
                let cell = editor.tableView(editor.tableView, cellForRowAt: IndexPath(row: row, section: 1))
                return try XCTUnwrap(cell as? IconButtonCell).iconButton
            }
        }
        editor.loadViewIfNeeded()
        XCTAssertEqual(try flags().map { $0.accessibilityTraits.contains(.selected) }, [false, true, false])

        try flags()[2].sendActions(for: .touchUpInside)
        checkSettings([10, 20, 30], 3)
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(try flags().map { $0.accessibilityTraits.contains(.selected) }, [false, false, true])
    }

    func testDeleteSetOnEditScreen() {
        let index = vc.mTimer.addBellSet()
        let editor = BellSetVC(timer: vc.mTimer, index: index) {}
        editor.loadViewIfNeeded()
        editor.deleteSet()
        editor.viewWillDisappear(false) // 削除したセットの名前を保存しようとしないこと
        XCTAssertEqual(vc.mTimer.bellSets.count, 1)
        checkSettings([10, 20, 30], 2)
    }
}
