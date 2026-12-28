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

            let root = try XCTUnwrap(info.view)
            let button = try XCTUnwrap(root.subviews.compactMap { $0 as? UIButton }.first)
            let labelsBottom = try XCTUnwrap(root.subviews.compactMap { $0 as? UILabel }.map { $0.frame.maxY }.max())
            XCTAssertGreaterThanOrEqual(button.frame.minY, labelsBottom, "\(width)x\(height)")
            XCTAssertLessThanOrEqual(button.frame.maxY, root.bounds.maxY, "\(width)x\(height)")
        }
    }
}
