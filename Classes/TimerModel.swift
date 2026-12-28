/*
  Presentation Timer for iPhone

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
import AVFoundation

let NUM_BELLS = 3

protocol TimerModelDelegate {
    func timerUpdated()
}

/**
 * タイマ情報　：ベル時刻およびベル音を管理
 */
class TimerInfo {
    // ベル時刻(秒)
    var bellTime: Int = -1

    // ベル音
    var soundBell: AVAudioPlayer?

    /**
     ベル鳴動
     */
    func playBell() {
        soundBell?.play()
    }

    /**
     ベル鳴動
     - Parameter delay: 遅延時間(秒)
     */
    func playBell(delay: TimeInterval) {
        if let b = soundBell {
            b.play(atTime: b.deviceCurrentTime + delay)
        }
    }

    /**
     ベル停止 (予約も取り消す)
     */
    func stopBell() {
        // 音の中断後は isPlaying が false でも途中の位置で止まっているので、常に先頭へ戻す
        soundBell?.stop()
        soundBell?.currentTime = 0
    }
}

/**
 Timer business logic
 */
class TimerModel: NSObject {
    var delegate: TimerModelDelegate?

    /** 現在のタイマ時間(経過秒) */
    var currentTime: Int {
        Int(elapsedTime)
    }

    /** プレゼン終了時刻タイマのインデックス(1 origin) */
    var countDownTarget: Int = 0

    /// 保存したセット。選択中のセットの時刻は mTimerInfo が最新なので、bellSets から読む
    private var mBellSets: [BellSet] = []

    /// 使っているセットの位置
    private(set) var currentSet = 0

    /** タイマ稼働中? */
    var timerRunning: Bool {
        get {
            isTimerRunning()
        }
    }

    /** Background モードに入っているか？ */
    private var mIsInBackground = false

    /** ベル情報 */
    private let mTimerInfo: [TimerInfo]

    /** 表示更新・ベル判定用のタイマ。経過時間の計測には使わない */
    private var mTimer: Timer? = nil

    /** 現在時刻(秒)を返す。起点は任意 */
    private let mClock: () -> TimeInterval

    /** 計測開始時刻。停止中は nil */
    private var mStartTime: TimeInterval? = nil

    /** 前回停止するまでの累積経過時間 */
    private var mAccumulatedTime: TimeInterval = 0

    /** ベルの判定が済んでいる時間(経過秒) */
    private var mLastCheckedTime: Int = 0

    /** 最後に鳴らしたベルのインデックス */
    private var mLastPlayBell: Int = -1

    private let mDefaults: UserDefaults

    private var mInterruptionObserver: NSObjectProtocol?

    /** 経過時間 */
    private var elapsedTime: TimeInterval {
        guard let start = mStartTime else { return mAccumulatedTime }
        return mAccumulatedTime + (mClock() - start)
    }

    /**
     時計合わせの影響を受けず、スリープ中も進む時計
     */
    static func monotonicTime() -> TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / TimeInterval(NSEC_PER_SEC)
    }

    /**
     - Parameter clock: 現在時刻を返す関数 (テスト用)
     - Parameter timerInfo: ベル情報 (テスト用)
     - Parameter defaults: 設定の保存先 (テスト用)
     */
    init(clock: @escaping () -> TimeInterval = TimerModel.monotonicTime,
         timerInfo: [TimerInfo] = (0..<NUM_BELLS).map { _ in TimerInfo() },
         defaults: UserDefaults = .standard) {
        mClock = clock
        mTimerInfo = timerInfo
        mDefaults = defaults
        super.init()

        for i in 0..<NUM_BELLS {
            let ti = mTimerInfo[i]

            let avp = loadWav(name: "\(i + 1)bell")
            ti.soundBell = avp
        }

        loadBellSets()

        mInterruptionObserver = NotificationCenter.default.addObserver(
                forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] notification in
            let type = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            if (type == AVAudioSession.InterruptionType.ended.rawValue) {
                self?.audioInterruptionEnded()
            }
        }
    }

    deinit {
        if let observer = mInterruptionObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    /** バックグランドで音がなるようにする */
    private func setBackgroundAudioEnable(enable: Bool) {
        let session = AVAudioSession.sharedInstance()
        do {
            if (enable) {
                // ほかのアプリの音を止めず、ほかのアプリの再生で予約済みのベルが止まらないようにする
                try? session.setCategory(.playback, options: .mixWithOthers)
                try? session.setActive(true)
            } else {
                try? session.setActive(false)
            }
        }
    }

    // MARK: ベルのセット

    /**
     保存したセットを読む。

     選択中のセットの時刻は、セットのなかった版と同じキー (bell1Time など) にも保存していて、そちらを優先する。
     セットのなかった版からの引き継ぎと、起動引数での指定のため
     */
    private func loadBellSets() {
        if let data = mDefaults.data(forKey: "bellSets"),
           let sets = try? JSONDecoder().decode([BellSet].self, from: data),
           !sets.isEmpty, sets.allSatisfy({ $0.isValid }) {
            mBellSets = sets
            currentSet = min(max(mDefaults.integer(forKey: "currentBellSet"), 0), sets.count - 1)
        } else {
            mBellSets = [BellSet(name: BellSet.defaultName(1), times: BellSet.defaultTimes, target: BellSet.defaultTarget)]
            currentSet = 0
        }

        applyCurrentSet()
        for i in 0..<NUM_BELLS {
            let time = mDefaults.integer(forKey: "bell\(i + 1)Time")
            if (time > 0) {
                mTimerInfo[i].bellTime = time
            }
        }
        let target = mDefaults.integer(forKey: "countDownTarget")
        if ((1...NUM_BELLS).contains(target)) {
            countDownTarget = target
        }
    }

    /// 選択中のセットの時刻をベルに反映する
    private func applyCurrentSet() {
        let set = mBellSets[currentSet]
        for i in 0..<NUM_BELLS {
            mTimerInfo[i].bellTime = set.times[i]
        }
        countDownTarget = set.target
    }

    /// ベルのセット。必ず 1 つ以上ある
    var bellSets: [BellSet] {
        var sets = mBellSets
        sets[currentSet].times = mTimerInfo.map { $0.bellTime }
        sets[currentSet].target = countDownTarget
        return sets
    }

    /**
     使うセットを切り替える
     - Returns: 切り替えたかどうか。動作中は切り替えない
     */
    @discardableResult
    func selectBellSet(_ index: Int) -> Bool {
        if (timerRunning) {
            return false
        }
        mBellSets = bellSets
        currentSet = index
        applyCurrentSet()
        saveDefaults()
        return true
    }

    /**
     初期値のセットを追加する。使うセットは変えない
     - Returns: 追加した位置
     */
    func addBellSet() -> Int {
        let names = Set(mBellSets.map { $0.name })
        var number = mBellSets.count + 1
        while (names.contains(BellSet.defaultName(number))) {
            number += 1
        }
        mBellSets.append(BellSet(name: BellSet.defaultName(number), times: BellSet.defaultTimes, target: BellSet.defaultTarget))
        saveDefaults()
        return mBellSets.count - 1
    }

    func updateBellSet(_ index: Int, _ update: (inout BellSet) -> Void) {
        var sets = bellSets
        update(&sets[index])
        mBellSets = sets
        applyCurrentSet()
        saveDefaults()
    }

    /// 最後の 1 つと、動作中に使っているセットは削除できない
    func canRemoveBellSet(_ index: Int) -> Bool {
        mBellSets.count > 1 && !(timerRunning && index == currentSet)
    }

    /**
     セットを削除する。使っているセットなら、1 つ前 (なければ次) のセットに切り替える
     - Returns: 削除したかどうか
     */
    @discardableResult
    func removeBellSet(_ index: Int) -> Bool {
        if (!canRemoveBellSet(index)) {
            return false
        }
        mBellSets = bellSets
        mBellSets.remove(at: index)
        if (index <= currentSet) {
            currentSet = max(currentSet - 1, 0)
        }
        applyCurrentSet()
        saveDefaults()
        return true
    }

    /// メイン画面にベルの時刻を表示するか
    var showsBellTimes: Bool {
        get { mDefaults.object(forKey: "showsBellTimes") as? Bool ?? true }
        set { mDefaults.set(newValue, forKey: "showsBellTimes") }
    }

    /**
     Save default values
     */
    func saveDefaults() {
        let defaults = mDefaults
        for i in 0..<NUM_BELLS {
            defaults.set(mTimerInfo[i].bellTime, forKey: "bell\(i + 1)Time")
        }
        defaults.set(countDownTarget, forKey: "countDownTarget")
        if let data = try? JSONEncoder().encode(bellSets) {
            defaults.set(data, forKey: "bellSets")
            defaults.set(currentSet, forKey: "currentBellSet")
        }
        defaults.synchronize()
    }

    /**
     get timer value
     - Parameter index:
     - Returns:
     */
    func bellTime(_ index: Int) -> Int {
        mTimerInfo[index].bellTime
    }

    func setBellTime(_ time: Int, index: Int) {
        mTimerInfo[index].bellTime = time
    }

    /**
     load wav file from resource
     - Parameter name:
     - Returns:
     */
    private func loadWav(name: String) -> AVAudioPlayer? {
        let url = URL(fileURLWithPath: Bundle.main.path(forResource: name, ofType: "wav")!)
        do {
            let audio = try AVAudioPlayer(contentsOf: url)
            return audio
        } catch {
            NSLog(error.localizedDescription)
            return nil
        }
    }

    /**
     Is timer running?
     - Returns:
     */
    func isTimerRunning() -> Bool {
        mTimer != nil
    }

    /**
     Start or stop timer (toggle)
    */
    func startTimer() {
        if (mTimer != nil) {
            return // do nothing
        }

        mStartTime = mClock()

        // 秒の変わり目からの遅れを抑えるため、1秒より短い間隔で確認する。
        // ピッカーの操作中なども動くように common モードで登録する。
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        mTimer = timer

        // Disable auto lock when timer is running
        UIApplication.shared.isIdleTimerDisabled = true

        setBackgroundAudioEnable(enable: true)
    }

    /**
     Stop timer
     */
    func stopTimer() {
        if (mTimer == nil) {
            return // do nothing
        }
        
        // stop timer
        mTimer?.invalidate()
        mTimer = nil
        mAccumulatedTime = elapsedTime
        mStartTime = nil

        // Enable auto lock
        UIApplication.shared.isIdleTimerDisabled = false

        setBackgroundAudioEnable(enable: false)
    }

    /**
     Reset timer
     */
    func resetTimer() {
        mAccumulatedTime = 0
        if (mStartTime != nil) {
            mStartTime = mClock()
        }
        mLastCheckedTime = 0
    }

    /**
     Ring bell manually
     */
    func manualBell() {
        playBell(0)
    }

    /**
     経過時間を確認し、秒が進んでいればベルを鳴らして表示を更新する
     */
    func tick() {
        // バックグランド中のベルは appSuspended で予約済み
        if (mTimer == nil || mIsInBackground) {
            return
        }

        let now = currentTime
        if (now == mLastCheckedTime) {
            return
        }

        // 前回の確認以降に時刻を過ぎたベルを鳴らす。複数あれば最も遅いものだけ
        let passed = (0..<NUM_BELLS).filter { mLastCheckedTime < bellTime($0) && bellTime($0) <= now }
        if let index = passed.max(by: { bellTime($0) < bellTime($1) }) {
            playBell(index)
        }
        mLastCheckedTime = now

        delegate?.timerUpdated()
    }

    private func playBell(_ index: Int) {
        if (mLastPlayBell >= 0) {
            mTimerInfo[mLastPlayBell].stopBell()
        }
        mTimerInfo[index].playBell()
        mLastPlayBell = index
    }

    /**
     秒を時分秒に変換する
     - Parameter seconds: 経過秒
     - Returns:
     */
    static func timeText(_ seconds: Int) -> String {
        let sec: Int = seconds % 60
        let mm = seconds / 60
        let min: Int = mm % 60
        let hour: Int = mm / 60

        if (hour > 0) {
            return String(format: "%d:%02d:%02d", hour, min, sec)
        }
        return String(format: "%02d:%02d", min, sec)
    }

    func appSuspended() {
        // 未処理のベルがあれば先に鳴らす
        tick()

        mIsInBackground = true
        if (mTimer == nil) {
            return // do nothing
        }

        // バックグランドで再生を行わせる
        scheduleRemainingBells()
    }

    /** まだ鳴っていないベルの再生を予約する */
    private func scheduleRemainingBells() {
        let elapsed = elapsedTime
        for ti in mTimerInfo {
            let delay = TimeInterval(ti.bellTime) - elapsed
            if (delay > 0) {
                ti.playBell(delay: delay)
            }
        }
    }

    /**
     電話などによる音の中断が終わったときの処理
     */
    func audioInterruptionEnded() {
        if (mTimer == nil) {
            return // do nothing
        }
        setBackgroundAudioEnable(enable: true)

        // 中断で止まった予約をやり直す。中断中に過ぎたベルは鳴らさない
        if (mIsInBackground) {
            mTimerInfo.forEach { $0.stopBell() }
            scheduleRemainingBells()
        }
    }

    func appResumed() {
        if (!mIsInBackground) {
            return // 初回起動時
        }
        mIsInBackground = false

        if (mTimer == nil) {
            return // do nothing
        }

        // 音の中断が終わった通知を受け取れていない場合に備える
        setBackgroundAudioEnable(enable: true)

        // まだ鳴っていないベルの予約を取り消す。鳴っている途中のベルは止めない
        let now = currentTime
        for ti in mTimerInfo where ti.bellTime > now {
            ti.stopBell()
        }

        // バックグランド中に過ぎたベルは予約再生で鳴っているので、鳴らし直さない
        mLastCheckedTime = now
    }
}
