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
        vc.view.frame = CGRect(x: 0, y: 0, width: width, height: height)
        parent.view.addSubview(vc.view)
        vc.didMove(toParent: parent)
        vc.view.layoutIfNeeded()

    }

    private func isBellListHidden(_ width: CGFloat, _ height: CGFloat,
                                  _ horizontal: UIUserInterfaceSizeClass,
                                  _ vertical: UIUserInterfaceSizeClass = .regular) throws -> Bool {
        let vc = PresentationTimerViewController(nibName: "PresentationTimerViewController", bundle: nil)
        try show(vc, width, height, horizontal, vertical)
        return try XCTUnwrap(vc.bell1Button?.superview).isHidden
    }

    func testBellListIsShownWhenThereIsRoom() throws {
        XCTAssertFalse(try isBellListHidden(820, 1180, .regular), "iPad 縦")
        XCTAssertFalse(try isBellListHidden(1180, 820, .regular), "iPad 横")
        XCTAssertFalse(try isBellListHidden(402, 874, .compact), "iPhone 縦")
        XCTAssertFalse(try isBellListHidden(320, 568, .compact), "iPhone SE 縦")
        XCTAssertFalse(try isBellListHidden(375, 600, .compact), "小さい縦長ウィンドウ")
    }

    func testBellListIsHiddenWhenItOverlapsTheDigits() throws {
        XCTAssertTrue(try isBellListHidden(820, 600, .regular))
        XCTAssertTrue(try isBellListHidden(580, 485, .compact))
        XCTAssertTrue(try isBellListHidden(320, 440, .compact))
        XCTAssertTrue(try isBellListHidden(874, 402, .compact, .compact), "iPhone 横")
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

    /// ベルの時刻に 0 秒を設定できないこと
    func testPickerDoesNotAllowZero() throws {
        final class Delegate: TimePickerViewDelegate {
            var seconds: [Int] = []
            func timePickerViewSetTime(_ seconds: Int) { self.seconds.append(seconds) }
            func timePickerViewSetCountdownTarget() {}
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
            let units = picker.subviews.compactMap { $0 as? UILabel }.filter { $0.text == title }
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

        // 情報ボタンと時刻の数字に重ならないこと
        let info = try XCTUnwrap(vc.view.subviews.first { $0 is UIButton && !($0 is CustomButton) })
        XCTAssertFalse(info.frame.intersects(try XCTUnwrap(vc.resetButton).frame), name)
        let label = try XCTUnwrap(vc.timeLabel), font = try XCTUnwrap(label.font), top = try XCTUnwrap(vc.bellButton).frame.minY
        let textWidth = (try XCTUnwrap(label.text) as NSString).size(withAttributes: [.font: font]).width
        let digitsBottom = label.frame.midY + font.capHeight * min(1, label.bounds.width / textWidth) / 2
        XCTAssertLessThanOrEqual(digitsBottom, top, name)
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
