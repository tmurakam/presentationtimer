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

class PresentationTimerViewController : UIViewController, TimePickerViewDelegate, TimerModelDelegate {
    @IBOutlet weak var timeLabel: UILabel?
    @IBOutlet weak var timeLabelTop: NSLayoutConstraint?
    @IBOutlet weak var timeLabelHeight: NSLayoutConstraint?
    @IBOutlet weak var bell1Button: UIButton?
    @IBOutlet weak var bell2Button: UIButton?
    @IBOutlet weak var bell3Button: UIButton?

    @IBOutlet weak var bellButton: UIButton?
    @IBOutlet weak var startStopButton: CustomButton?
    @IBOutlet weak var resetButton: CustomButton?

    var mTimer = TimerModel()
    var mIsCountDown = false

    var mColor0 = UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
    var mColor1 = UIColor(red: 1.0, green: 1.0, blue: 0.0, alpha: 1.0)
    var mColor2 = UIColor(red: 1.0, green: 0.2, blue: 0.8, alpha: 1.0)
    var mColor3 = UIColor(red: 1.0, green: 0.35, blue: 0.3, alpha: 1.0)

    var mEditingItem: Int = -1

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

        // ベルの時刻は、そのベルを過ぎた後の数字と同じ色にする
        bell1Button?.setTitleColor(mColor1, for: .normal)
        bell2Button?.setTitleColor(mColor2, for: .normal)
        bell3Button?.setTitleColor(mColor3, for: .normal)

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
        updateButtonTitle()
        updateTimeLabel()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
    }

    /**
     Update values of time buttons
     */
    func updateButtonTitle() {
        for i in 0..<3 {
            var button: UIButton?
            switch i {
            case 0:
                button = bell1Button
            case 1:
                button = bell2Button
            case 2:
                button = bell3Button
            default:
                break
            }
            let time = mTimer.bellTime(i)
            let timeText = TimerModel.timeText(time)
            button?.setTitle(timeText, for: .normal)
            button?.setTitle(timeText, for: .highlighted)
        }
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

    /**
     Called when time buttons are tapped
     */
    @IBAction func bellButtonTapped(_ sender: UIButton) {
        if (sender === bell1Button) {
            mEditingItem = 1;
        } else if (sender === bell2Button) {
            mEditingItem = 2;
        } else {
            mEditingItem = 3;
        }
        let sec = mTimer.bellTime(mEditingItem - 1)

        let vc = TimePickerViewController()
        vc.delegate = self
        vc.seconds = sec
        vc.isCountdownTarget = (mEditingItem == mTimer.countDownTarget)

        let nv = UINavigationController(rootViewController: vc)
        nv.modalPresentationStyle = .formSheet
        present(nv, animated: true)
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

        // 数字の中心。縦に余裕がなければ、ボタンの上の中央にする
        let isLarge = traitCollection.horizontalSizeClass == .regular && traitCollection.verticalSizeClass == .regular
        let center = min(safeTop + (isLarge ? 260 : 164), (safeTop + bottom) / 2)
        let baseline = center + font.capHeight / 2

        label.attributedText = timeAttributedText(text, font: font, color: label.textColor)
        timeLabelHeight?.constant = ceil(font.lineHeight)
        timeLabelTop?.constant = baseline - font.ascender - safeTop

        // ウィンドウが低く、ベル一覧が数字に重なる場合はベル一覧を隠す
        if let bellList = bell1Button?.superview {
            bellList.isHidden = bellList.convert(bellList.bounds, to: view).minY < baseline + 8
        }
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

    @IBAction func showHelp(_ sender: Any) {
        let vc = InfoVC()
        let nv = UINavigationController(rootViewController: vc)
        nv.modalPresentationStyle = .formSheet
        present(nv, animated: true)
    }

    // MARK: TimePickerViewDelegate

    func timePickerViewSetTime(_ seconds: Int) {
        mTimer.setBellTime(seconds, index: mEditingItem - 1)
        mTimer.saveDefaults()
        updateButtonTitle()
    }

    func timePickerViewSetCountdownTarget() {
        mTimer.countDownTarget = mEditingItem
        mTimer.saveDefaults()
        updateTimeLabel()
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
