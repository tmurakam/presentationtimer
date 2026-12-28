import AVFoundation
import XCTest
@testable import PresentationTimer

/// ベルの操作を記録する TimerInfo
private class FakeTimerInfo: TimerInfo {
    var playCount = 0
    var scheduledDelays: [TimeInterval] = []
    var stopCount = 0

    override func playBell() { playCount += 1 }
    override func playBell(delay: TimeInterval) { scheduledDelays.append(delay) }
    override func stopBell() { stopCount += 1 }
}

final class TimerModelTests: XCTestCase {
    private let suiteName = "TimerModelTests"
    private var defaults: UserDefaults!
    private var now: TimeInterval = 1000
    private var bells: [FakeTimerInfo] = []
    private var model: TimerModel!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: suiteName)
        defaults.removePersistentDomain(forName: suiteName)
        now = 1000
        bells = (0..<NUM_BELLS).map { _ in FakeTimerInfo() }
        model = TimerModel(clock: { [unowned self] in self.now }, timerInfo: bells, defaults: defaults)
        for (i, time) in [10, 20, 30].enumerated() {
            model.setBellTime(time, index: i)
        }
    }

    override func tearDown() {
        model.stopTimer()
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    private func advance(_ seconds: TimeInterval) {
        now += seconds
        model.tick()
    }

    private var playCounts: [Int] { bells.map { $0.playCount } }

    // MARK: 経過時間

    func testElapsedTimeDoesNotDependOnTicks() {
        model.startTimer()
        now += 125.5 // tick が一度も来なくても進む
        XCTAssertEqual(model.currentTime, 125)
    }

    func testPauseKeepsFractionOfSecond() {
        for _ in 0..<10 {
            model.startTimer()
            now += 0.75
            model.stopTimer()
            now += 100 // 停止中は進まない
        }
        XCTAssertEqual(model.currentTime, 7)
    }

    func testRepeatedBackgroundDoesNotLoseTime() {
        model.startTimer()
        for _ in 0..<10 {
            now += 0.25
            model.appSuspended()
            now += 1.75
            model.appResumed()
        }
        XCTAssertEqual(model.currentTime, 20)
    }

    func testReset() {
        model.startTimer()
        advance(15)
        model.stopTimer()
        model.resetTimer()
        XCTAssertEqual(model.currentTime, 0)

        model.startTimer()
        advance(10)
        XCTAssertEqual(playCounts, [2, 0, 0], "リセット後は同じベルがもう一度鳴る")
    }

    // MARK: ベル

    func testEachBellRingsOnce() {
        model.startTimer()
        for _ in 0..<400 {
            advance(0.125)
        }
        XCTAssertEqual(playCounts, [1, 1, 1])
    }

    func testBellRingsEvenIfItsSecondIsSkipped() {
        model.startTimer()
        advance(9)
        advance(3)
        XCTAssertEqual(playCounts, [1, 0, 0])
    }

    func testOnlyLatestBellRingsWhenSeveralArePassed() {
        model.startTimer()
        advance(25)
        XCTAssertEqual(playCounts, [0, 1, 0])
    }

    // MARK: バックグラウンド

    func testRemainingBellsAreScheduledWithExactDelay() {
        model.startTimer()
        advance(12.5)
        model.appSuspended()
        XCTAssertEqual(bells.map { $0.scheduledDelays }, [[], [7.5], [17.5]])
    }

    func testBellPassedInBackgroundDoesNotRingAgain() {
        model.startTimer()
        advance(5)
        model.appSuspended()
        now += 10 // 15 秒
        model.appResumed()
        model.tick()
        advance(1)
        XCTAssertEqual(playCounts, [0, 0, 0])
        XCTAssertEqual(bells.map { $0.stopCount }, [0, 1, 1], "未来の予約だけを取り消す")

        advance(4) // 20 秒
        XCTAssertEqual(playCounts, [0, 1, 0])
    }

    func testTicksAreIgnoredInBackground() {
        model.startTimer()
        model.appSuspended()
        advance(15)
        XCTAssertEqual(playCounts, [0, 0, 0])
    }

    func testSuspendWhileStopped() {
        model.appSuspended()
        now += 60
        model.appResumed()
        XCTAssertEqual(model.currentTime, 0)
        XCTAssertEqual(bells.flatMap { $0.scheduledDelays }, [])
    }

    // MARK: 音の中断

    private func postInterruption(_ type: AVAudioSession.InterruptionType) {
        NotificationCenter.default.post(name: AVAudioSession.interruptionNotification, object: nil,
                userInfo: [AVAudioSessionInterruptionTypeKey: type.rawValue])
    }

    func testRemainingBellsAreRescheduledAfterInterruption() {
        model.startTimer()
        model.appSuspended()
        now += 5
        postInterruption(.began)
        now += 10 // 15 秒。1 つ目のベルは中断中に過ぎた
        postInterruption(.ended)
        XCTAssertEqual(bells.map { $0.scheduledDelays }, [[10], [20, 5], [30, 15]])
        XCTAssertEqual(bells.map { $0.stopCount }, [1, 1, 1], "中断前の予約は取り消す")
        XCTAssertEqual(playCounts, [0, 0, 0])
    }

    func testInterruptionInForegroundDoesNotScheduleBells() {
        model.startTimer()
        advance(5)
        postInterruption(.began)
        postInterruption(.ended)
        XCTAssertEqual(bells.flatMap { $0.scheduledDelays }, [])
        advance(5)
        XCTAssertEqual(playCounts, [1, 0, 0])
    }

    func testInterruptionWhileStoppedDoesNothing() {
        model.appSuspended()
        postInterruption(.ended)
        XCTAssertEqual(bells.flatMap { $0.scheduledDelays }, [])
    }

    // MARK: 実際のタイマー

    func testTimerFiresWhileTracking() {
        let real = TimerModel(timerInfo: bells, defaults: defaults)
        for i in 0..<NUM_BELLS {
            real.setBellTime(i == 0 ? 1 : 100, index: i)
        }
        real.startTimer()
        defer { real.stopTimer() }

        // ピッカー操作中と同じ run loop モードだけを回す
        let limit = Date(timeIntervalSinceNow: 3)
        while bells[0].playCount == 0 && Date() < limit {
            RunLoop.main.run(mode: .tracking, before: Date(timeIntervalSinceNow: 0.1))
        }
        XCTAssertEqual(bells[0].playCount, 1)
    }

    // MARK: 設定の保存

    /// 保存した設定が、次の起動で読み込まれること
    func testSettingsAreRestored() {
        for (i, time) in [61, 122, 3723].enumerated() {
            model.setBellTime(time, index: i)
        }
        model.countDownTarget = 3
        model.saveDefaults()

        let restored = TimerModel(defaults: defaults)
        XCTAssertEqual((0..<NUM_BELLS).map { restored.bellTime($0) }, [61, 122, 3723])
        XCTAssertEqual(restored.countDownTarget, 3)
    }

    /// 以前のバージョン (4.4.0 など) で保存した設定を引き継ぐこと。キーの名前は変えない
    func testSettingsOfOlderVersionsAreRead() {
        defaults.set(300, forKey: "bell1Time")
        defaults.set(420, forKey: "bell2Time")
        defaults.set(600, forKey: "bell3Time")
        defaults.set(1, forKey: "countDownTarget")

        let restored = TimerModel(defaults: defaults)
        XCTAssertEqual((0..<NUM_BELLS).map { restored.bellTime($0) }, [300, 420, 600])
        XCTAssertEqual(restored.countDownTarget, 1)
    }

    func testDefaultSettings() {
        let initial = TimerModel(defaults: defaults)
        XCTAssertEqual((0..<NUM_BELLS).map { initial.bellTime($0) }, [13 * 60, 15 * 60, 20 * 60])
        XCTAssertEqual(initial.countDownTarget, 2)
    }

    // MARK: 文字列

    func testTimeText() {
        XCTAssertEqual([0, 59, 60, 3599, 3600, 3723, 36000].map { TimerModel.timeText($0) },
                ["00:00", "00:59", "01:00", "59:59", "1:00:00", "1:02:03", "10:00:00"])
    }

    /// 英語と日本語で、同じ文字列がそろっていること
    func testLocalizedStringsHaveTheSameKeys() throws {
        for table in ["Localizable", "InfoPlist"] {
            let strings = try ["Base", "ja"].map { language -> [String: String] in
                let url = try XCTUnwrap(Bundle.main.url(forResource: table, withExtension: "strings",
                        subdirectory: nil, localization: language), "\(table) \(language)")
                return try XCTUnwrap(NSDictionary(contentsOf: url) as? [String: String])
            }
            XCTAssertFalse(strings[0].isEmpty, table)
            XCTAssertEqual(strings[0].keys.sorted(), strings[1].keys.sorted(), table)
            XCTAssertFalse(strings.contains { $0.values.contains("") }, table)
        }
    }
}
