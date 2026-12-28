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

class PresentationTimerViewController : UIViewController, TimerModelDelegate {
    @IBOutlet weak var timeLabel: UILabel?
    @IBOutlet weak var timeLabelTop: NSLayoutConstraint?
    @IBOutlet weak var timeLabelHeight: NSLayoutConstraint?
    @IBOutlet weak var bellButton: UIButton?
    @IBOutlet weak var startStopButton: CustomButton?
    @IBOutlet weak var resetButton: CustomButton?
    @IBOutlet weak var settingsButton: UIButton?

    // 設定ボタンの位置。横長の画面では右下、縦長の画面では右上
    @IBOutlet var settingsBottom: NSLayoutConstraint?
    @IBOutlet var settingsTrailing: NSLayoutConstraint?
    private var settingsPortrait: [NSLayoutConstraint] = []

    /// 使っているセットの名前とベルの時刻。押すと設定画面を開く
    let summaryButton = UIButton(type: .system)

    var mTimer = TimerModel()
    var mIsCountDown = false

    var mColor0 = UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
    var mColor1 = UIColor(red: 1.0, green: 1.0, blue: 0.0, alpha: 1.0)
    var mColor2 = UIColor(red: 1.0, green: 0.2, blue: 0.8, alpha: 1.0)
    var mColor3 = UIColor(red: 1.0, green: 0.35, blue: 0.3, alpha: 1.0)

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    override init(nibName: String?, bundle: Bundle?) {
        super.init(nibName: nibName, bundle: nil)
    }

    /** Initialize */
    override func viewDidLoad() {
        super.viewDidLoad()

        mTimer.delegate = self;

        updateStartStopButton()
        resetButton?.setTitle(NSLocalizedString("Reset", comment: ""), systemImage: "arrow.counterclockwise",
                color: UIColor(red: 0.45, green: 0.74, blue: 1.0, alpha: 1.0))

        settingsButton?.setImage(UIImage(systemName: "gearshape",
                withConfiguration: UIImage.SymbolConfiguration(pointSize: 20)), for: .normal)
        settingsButton?.accessibilityLabel = NSLocalizedString("Settings", comment: "")

        if let button = settingsButton {
            let safeArea = view.safeAreaLayoutGuide
            settingsPortrait = [button.topAnchor.constraint(equalTo: safeArea.topAnchor, constant: 8),
                                button.trailingAnchor.constraint(equalTo: safeArea.trailingAnchor, constant: -8)]
        }

        summaryButton.titleLabel?.adjustsFontSizeToFitWidth = true
        summaryButton.titleLabel?.minimumScaleFactor = 0.6
        summaryButton.addTarget(self, action: #selector(showSettings), for: .touchUpInside)
        view.addSubview(summaryButton)

        bellButton?.setImage(UIImage(named: "bell40")?.withRenderingMode(.alwaysOriginal), for: .normal)

        // timeLabel に対するタッチイベントを有効にする。
        // タッチイベントは touchesBegan で取る
        timeLabel?.isUserInteractionEnabled = true
        timeLabel?.tag = 100; // dummy tag

        // 大きさは layoutTimeLabel で決める
        timeLabel?.adjustsFontSizeToFitWidth = false
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        updateTimeLabel()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
    }

    /**
     Start or stop timer (toggle)
     */
    @IBAction func startStopTimer(_ sender: Any) {
        if (!mTimer.timerRunning) {
            mTimer.startTimer()
        } else {
            mTimer.stopTimer()
        }
        updateStartStopButton()
    }

    /// 動作中かどうかに合わせて、開始・一時停止ボタンとリセットボタンを更新する
    private func updateStartStopButton() {
        if (mTimer.timerRunning) {
            startStopButton?.setTitle(NSLocalizedString("Pause", comment: ""), systemImage: "pause.fill",
                    color: UIColor(red: 1.0, green: 0.65, blue: 0.15, alpha: 1.0))
        } else {
            startStopButton?.setTitle(NSLocalizedString("Start", comment: ""), systemImage: "play.fill",
                    color: UIColor(red: 0.30, green: 0.87, blue: 0.42, alpha: 1.0))
        }
        resetButton?.isEnabled = !mTimer.timerRunning
    }

    /**
     Reset timer value
     */
    @IBAction func resetTimer(_ sender: Any) {
        mTimer.resetTimer()
        updateTimeLabel()
    }
    
    /**
     Ring bell manually
     */
    @IBAction func manualBell(_ sender: Any) {
        mTimer.manualBell()
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        //super.touchesBegan(touches, with: event)
        let touch = event?.allTouches?.first
        if (touch?.view?.tag == timeLabel?.tag) {
            invertCountDown()
        }
    }

    /**
     Toggle count down mode
     */
    func invertCountDown() {
        mIsCountDown = !mIsCountDown;
        updateTimeLabel()
    }

    /**
     Timer handler : called for each 1 second.
     */
    func timerUpdated() {
        updateTimeLabel()
    }

    /**
     Update time label
     */
    func updateTimeLabel() {
        var t = 0
        if (!mIsCountDown) {
            t = mTimer.currentTime;
        } else {
            var cdt = mTimer.countDownTarget;
            if (cdt < 1 || 3 < cdt) {
                cdt = 2;
            }
            t = mTimer.bellTime(cdt - 1) - mTimer.currentTime;
            if (t < 0) {
                t = -t
            }
        }
        timeLabel?.text = TimerModel.timeText(t)

        var col: UIColor?
        if (mTimer.currentTime >= mTimer.bellTime(2)) {
            col = mColor3;
        } else if (mTimer.currentTime >= mTimer.bellTime(1)) {
            col = mColor2;
        } else if (mTimer.currentTime >= mTimer.bellTime(0)) {
            col = mColor1;
        } else {
            col = mColor0;
        }

        timeLabel?.textColor = col

        layoutTimeLabel()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        let landscape = [settingsBottom, settingsTrailing].compactMap { $0 }
        if (view.bounds.height > view.bounds.width) {
            NSLayoutConstraint.deactivate(landscape)
            NSLayoutConstraint.activate(settingsPortrait)
        } else {
            NSLayoutConstraint.deactivate(settingsPortrait)
            NSLayoutConstraint.activate(landscape)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutTimeLabel()
    }

    /**
     時刻の数字を、横幅いっぱいで、かつボタンに重ならない最大の大きさにする。

     UILabel の自動縮小は、数字の上下の余白も含めた高さで縮めてしまうため使わない
     */
    private func layoutTimeLabel() {
        guard let label = timeLabel, let text = label.text, let button = bellButton,
              let base = UIFont(name: "HelveticaNeue-Medium", size: 100) else { return }

        let safeTop = view.safeAreaInsets.top
        let bottom = button.frame.minY - 4
        let baseWidth = timeAttributedText(text, font: base, color: label.textColor).size().width
        let width = view.bounds.width - view.safeAreaInsets.left - view.safeAreaInsets.right
        guard baseWidth > 0, width > 0, bottom > safeTop else { return }

        let scale = min(width / baseWidth, (bottom - safeTop) / base.capHeight)
        let font = base.withSize((base.pointSize * scale).rounded(.down))

        let center = (safeTop + bottom) / 2
        let baseline = center + font.capHeight / 2

        label.attributedText = timeAttributedText(text, font: font, color: label.textColor)
        timeLabelHeight?.constant = ceil(font.lineHeight)
        timeLabelTop?.constant = baseline - font.ascender - safeTop

        layoutSummary(top: baseline, bottom: bottom)
    }

    /// 数字とボタンの間に、使っているセットの名前とベルの時刻を置く。場所がなければ隠す
    private func layoutSummary(top: CGFloat, bottom: CGFloat) {
        let isLarge = traitCollection.horizontalSizeClass == .regular && traitCollection.verticalSizeClass == .regular
        let height: CGFloat = isLarge ? 60 : 40
        let gap = bottom - top
        summaryButton.isHidden = !mTimer.showsBellTimes || gap < height
        if (summaryButton.isHidden) {
            return
        }

        summaryButton.frame = CGRect(x: view.safeAreaInsets.left + 12, y: top + min((gap - height) / 2, height * 0.6),
                width: view.bounds.width - view.safeAreaInsets.left - view.safeAreaInsets.right - 24, height: height)

        let title = summaryText(width: summaryButton.bounds.width, scale: isLarge ? 1.5 : 1)
        if (summaryButton.attributedTitle(for: .normal) != title) {
            summaryButton.setAttributedTitle(title, for: .normal)
        }
    }

    private func summaryText(width: CGFloat, scale: CGFloat) -> NSAttributedString {
        let sets = mTimer.bellSets
        // セットが 1 つだけなら、名前は出さない
        var name = sets.count > 1 ? sets[mTimer.currentSet].name : ""

        // ベルの時刻は、そのベルを過ぎた後の数字と同じ色にする
        let times = NSMutableAttributedString()
        for (time, color) in zip(sets[mTimer.currentSet].times, [mColor1, mColor2, mColor3]) {
            times.append(NSAttributedString(string: (times.length > 0 ? "   " : "") + TimerModel.timeText(time), attributes: [
                .font: UIFont.monospacedDigitSystemFont(ofSize: 20 * scale, weight: .semibold), .foregroundColor: color]))
        }

        func nameText(_ text: String) -> NSAttributedString {
            NSAttributedString(string: text.isEmpty ? "" : text + "   ", attributes: [
                .font: UIFont.systemFont(ofSize: 17 * scale), .foregroundColor: UIColor.lightGray])
        }

        // 時刻が欠けないよう、長い名前は途中で切る
        var label = nameText(name)
        while (!name.isEmpty && (label.size().width + times.size().width) * 0.8 > width) {
            name.removeLast()
            label = nameText(name.isEmpty ? "" : name + "…")
        }

        let result = NSMutableAttributedString(attributedString: label)
        result.append(times)
        return result
    }

    /// コロンを数字の上下中央にそろえた時刻の文字列を作る
    private func timeAttributedText(_ text: String, font: UIFont, color: UIColor) -> NSAttributedString {
        // コロンを上げても行の高さが変わらず、数字の位置が動かないようにする
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        paragraph.minimumLineHeight = font.lineHeight
        paragraph.maximumLineHeight = font.lineHeight

        let result = NSMutableAttributedString(string: text,
                attributes: [.font: font, .foregroundColor: color, .paragraphStyle: paragraph])

        // Helvetica Neue の四角いコロンは目立ちすぎるので、点の丸いシステムフォントにする
        let colonFont = UIFont.systemFont(ofSize: font.pointSize, weight: .medium)
        let offset = glyphBounds("0", font).midY - glyphBounds(":", colonFont).midY

        for (i, c) in text.utf16.enumerated() where c == UInt16(UInt8(ascii: ":")) {
            result.addAttributes([.font: colonFont, .baselineOffset: offset], range: NSRange(location: i, length: 1))
        }
        return result
    }

    /// 文字の実際の形の範囲 (基準線が y = 0)
    private func glyphBounds(_ character: Character, _ font: UIFont) -> CGRect {
        var characters = Array(String(character).utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        CTFontGetGlyphsForCharacters(font, &characters, &glyphs, characters.count)
        return CTFontGetBoundingRectsForGlyphs(font, .default, &glyphs, nil, glyphs.count)
    }

    @IBAction func showSettings(_ sender: Any) {
        let vc = SettingsVC(timer: mTimer) { [weak self] in
            self?.updateTimeLabel()
        }
        let nv = UINavigationController(rootViewController: vc)
        nv.modalPresentationStyle = .formSheet
        present(nv, animated: true)
    }

    // MARK: Suspend support

    /// サスペンド移行
    func appSuspended() {
        mTimer.appSuspended()
    }

    /// レジューム処理
    func appResumed() {
        mTimer.appResumed()
        updateTimeLabel()
    }
}
