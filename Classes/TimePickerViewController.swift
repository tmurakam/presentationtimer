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

protocol TimePickerViewDelegate: AnyObject {
    func timePickerViewSetTime(_ seconds: Int)
    func timePickerViewSetCountdownTarget()
}

class TimePickerViewController: UIViewController, UIPickerViewDataSource, UIPickerViewDelegate {
    //@IBOutlet weak var mPicker: UIDatePicker?
    @IBOutlet weak var mPickerView: UIPickerView?
    @IBOutlet weak var mCdtButton: UIButton?

    var seconds: Int = 0

    /// 編集中のベルがプレゼン終了時間かどうか
    var isCountdownTarget = false

    weak var delegate: TimePickerViewDelegate?

    private let unitLabels: [UILabel] = ["hour", "min", "sec"].map { title in
        let label = UILabel()
        label.text = NSLocalizedString(title, comment: "")
        label.textColor = .white
        return label
    }
    private var lastPickerWidth: CGFloat = 0

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    init() {
        super.init(nibName: "TimePickerViewController", bundle: nil)
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        //picker.datePickerMode = UIDatePickerModeCountDownTimer;

        self.title = NSLocalizedString("Set Time", comment: "")
        self.navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .cancel, target: self,
                action: #selector(onCancel))
        self.navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .done, target: self,
                action: #selector(onDone))

        unitLabels.forEach { mPickerView?.addSubview($0) }

        setupCountdownTargetButton()
        updateCountdownTargetButton()
    }

    private func setupCountdownTargetButton() {
        let title = NSLocalizedString("Use as presentation end time", comment: "")

        var config = UIButton.Configuration.plain()
        config.title = title
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { attributes in
            var attributes = attributes
            attributes.font = UIFont(name: "Helvetica-Bold", size: 15)
            return attributes
        }
        config.imagePadding = 8
        mCdtButton?.configuration = config

        // XIB で設定された各状態のタイトルが優先されるため、こちらも更新する
        mCdtButton?.setTitle(title, for: .normal)
        mCdtButton?.setTitle(title, for: .highlighted)
    }

    /// プレゼン終了時間ボタンの表示を更新する (選択中はチェック付き)
    private func updateCountdownTargetButton() {
        mCdtButton?.configuration?.image = UIImage(systemName: isCountdownTarget ? "checkmark.circle.fill" : "circle")

        if (isCountdownTarget) {
            mCdtButton?.accessibilityTraits.insert(.selected)
        } else {
            mCdtButton?.accessibilityTraits.remove(.selected)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutUnitLabels()
    }

    /// 単位のラベルを各列の数字に合わせて配置する (ウィンドウサイズの変更や回転にも追従する)
    private func layoutUnitLabels() {
        guard let picker = mPickerView else { return }
        let size = picker.bounds.size

        for (i, label) in unitLabels.enumerated() {
            label.frame = CGRect(x: 42 + size.width / 3 * CGFloat(i), y: size.height / 2 - 15, width: 75, height: 30)
            picker.bringSubviewToFront(label)
        }

        // 数字の幅はピッカーの幅から決めているので、幅が変わったら作り直す (選択中の値は変わらない)
        if (size.width != lastPickerWidth) {
            lastPickerWidth = size.width
            picker.reloadAllComponents()
        }
    }

    override func viewWillAppear(_ animated: Bool) {
        //super.viewWillAppear(animated)

        //TODO:
        //mPicker.countDownDuration = (double)mSeconds;

        let hour = self.seconds / 3600
        let min = (self.seconds / 60) % 60
        let sec = self.seconds % 60

        mPickerView?.selectRow(hour, inComponent: 0, animated: false)
        mPickerView?.selectRow(min, inComponent: 1, animated: false)
        mPickerView?.selectRow(sec, inComponent: 2, animated: false)
    }
    
    // MARK: UIPickerViewDataSource
    func numberOfComponents(in pickerView: UIPickerView) -> Int {
        return 3
    }

    func pickerView(_ pickerView: UIPickerView, numberOfRowsInComponent component: Int) -> Int {
        switch (component) {
        case 0:
            return 10  // up to 10 hours
        default:
            return 60  // up to 59 min, 59 sec
        }
    }

    // MARK: UIPickerViewDelegate
    func pickerView(_ pickerView: UIPickerView, titleForRow row: Int, forComponent component: Int) -> String? {
        return "\(row)"
    }

    func pickerView(_ pickerView: UIPickerView, viewForRow row: Int, forComponent component: Int, reusing view: UIView?) -> UIView {
        let columnView = UILabel(frame: CGRect(x: 35, y: 0, width: pickerView.bounds.size.width / 3 - 35, height: 30))
        columnView.text = "\(row)"
        columnView.textColor = .white
        columnView.textAlignment = .left
        return columnView;
    }

    func pickerView(_ pickerView: UIPickerView, didSelectRow row: Int, inComponent component: Int) {
        // 0 秒は設定できないので、1 秒に戻す
        if (selectedSeconds == 0) {
            pickerView.selectRow(1, inComponent: 2, animated: true)
        }
    }

    /// ピッカーで選択中の時間(秒)
    private var selectedSeconds: Int {
        guard let picker = mPickerView else { return 0 }
        return picker.selectedRow(inComponent: 0) * 3600 + picker.selectedRow(inComponent: 1) * 60
                + picker.selectedRow(inComponent: 2)
    }

    /*
    func pickerView(_ pickerView: UIPickerView, attributedTitleForRow row: Int, forComponent component: Int) -> NSAttributedString? {
        switch (component) {
        case 0:
            return "hour";
        case 1:
            return "min";
        case 2:
            return "sec"
        default:
            return "?";
        }
    }
    */

    @IBAction func onDone() {
        // ピッカーが止まる前に完了を押した場合も、0 秒にはしない
        self.seconds = max(1, selectedSeconds)
        delegate?.timePickerViewSetTime(self.seconds)
        if (isCountdownTarget) {
            delegate?.timePickerViewSetCountdownTarget()
        }
        dismiss(animated: true)
    }

    @IBAction func onCancel() {
        dismiss(animated: true)
    }

    @IBAction func onSetCountdownTarget(_ sender: Any) {
        // 終了時間は必ずどれか1つのベルなので、解除はできない。保存は onDone で行う
        isCountdownTarget = true
        updateCountdownTargetButton()
    }

    override var shouldAutorotate: Bool {
        return true
    }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        return .all
    }
}
