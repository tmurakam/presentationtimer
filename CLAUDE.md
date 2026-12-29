# CLAUDE.md

プレゼンタイマ for iOS。UIKit + XIB の小さな Swift アプリ (iPhone / iPad、日本語・英語)。
Android 版は別リポジトリ (presentationtimer-android)。

## コンセプト

時刻をできるだけ大きく表示する。学会などでかなり遠くから見るため、数字は画面の横幅いっぱいにしている。

- ほかの部品のために数字を縮めない。場所が足りないときは、ほかの部品を縮めるか隠す (例: 低いウィンドウではベルの時刻の行を隠す)。
- ボタンなどは、数字に重ねず、数字より目立たせない。
- 数字の大きさと位置は `PresentationTimerViewController.layoutTimeLabel()` で計算する。`UILabel` の自動縮小は、余白のせいで横幅いっぱいになる前に縮むことがあるので使わない。

## ビルド

Xcode プロジェクトを直接使う。依存は Swift Package Manager の Firebase (Analytics, Crashlytics) のみ。

```sh
xcodebuild -project PresentationTimer.xcodeproj -scheme PresentationTimer \
  -configuration Debug -destination 'platform=iOS Simulator,name=<シミュレータ名>' build
```

- テストは `PresentationTimerTests` ターゲット (`Tests/`)。上のコマンドの `build` を `test` に変えて実行する。対象は計時とベルの予約、設定の保存、時刻の表示と色、ウィンドウサイズ別のレイアウト。実際の音とタップ操作は対象外なので、実機で確認する。
- `Package.resolved` を Git で管理している。依存を更新したら一緒にコミットする。
- Swift ファイルを追加したら `project.pbxproj` への登録も必要 (フォルダ自動同期ではない)。

## 構成

- `Classes/AppDelegate.swift`: Firebase の初期化のみ。
- `Classes/SceneDelegate.swift`: ウィンドウ生成と、バックグラウンド移行・復帰の通知。
- `Classes/PresentationTimerViewController.swift`: メイン画面。
- `Classes/TimerModel.swift`: タイマーとベルのロジック、設定の保存 (UserDefaults)。
- `Classes/BellSet.swift`: ベルの時刻のセット。
- `Classes/SettingsVC.swift`: 設定画面 (セットの切り替えなど)。
- `Classes/BellSetVC.swift`: セットの編集画面。
- `Classes/TimePickerViewController.swift`: ベル時刻の設定画面。
- `Classes/InfoVC.swift`: 情報画面。
- `Resources/`: XIB、ローカライズ文字列 (`Base.lproj` が英語、`ja.lproj` が日本語)、ベル音。

`main.m` は Objective-C 時代の残りで、ビルド対象外。`work/` はアイコンやスクリーンショットの素材置き場。

## 注意点

- 最低バージョンは iOS 17.0。手元のシミュレータか実機で動作確認できる版より下げない (確認できない版に配ると、動かなかったときに直しても確かめられない)。リリース前に、最低バージョンのシミュレータでもテストと画面の確認をする。
- UIScene ライフサイクルは必須 (iOS 27 SDK でビルドすると、未対応アプリは起動時に落ちる)。ライフサイクル処理は `AppDelegate` ではなく `SceneDelegate` に書く。
- 経過時間は `TimerModel` が開始時刻との差で計算する (時計合わせの影響を受けず、スリープ中も進む `CLOCK_MONOTONIC_RAW` を使用。`CLOCK_MONOTONIC` は時計合わせの影響を受けうる)。`Timer` は表示更新とベル判定のきっかけにすぎないので、回数を数えて時間を計らない。
- バックグラウンド中は `TimerModel` の定期処理を無視する。移行時に残りのベルを `AVAudioPlayer.play(atTime:)` で予約し、復帰時にまだ鳴っていない予約を取り消す。ここを変えたら、バックグラウンド中のベル、復帰後の経過時間、ベルの二重鳴りを確認する。
- 音はほかのアプリと同時に鳴らす設定 (`.mixWithOthers`)。外すと、ほかのアプリの再生で予約済みのベルが止まる。電話などの中断後は残りのベルを予約し直す。ここを変えたら、バックグラウンド中に動画再生と電話を実機で試す。
- Firebase (Analytics, Crashlytics) は、実機の Release ビルドでだけ起動する。データが届くかの確認は、Release ビルドを実機に入れて行う。
- Other Linker Flags の `-ObjC` は外さない。外すと、エラーも警告もなく Firebase Analytics が起動しなくなる。
- ベルのセットは UserDefaults の `bellSets` に保存する。選択中のセットの時刻は、セットのなかった版と同じ `bell1Time` などにも必ず保存し、読むときはそちらを優先する (古い版からの引き継ぎと、起動引数での指定のため)。
- 画面の文字列を追加・変更したら、`Base.lproj` と `ja.lproj` の両方を更新する。

### ベルの動作確認

起動引数でベル時刻 (秒) を短くできる。

```sh
xcrun simctl launch <device> org.tmurakam.presentationTimer -bell1Time 30 -bell2Time 60 -bell3Time 90
# 実機では、引数が devicectl に解釈されないよう -- で区切る
xcrun devicectl device process launch --device <device> -- org.tmurakam.presentationTimer -bell1Time 30 -bell2Time 60 -bell3Time 90
```

## Git とリリース

- Git flow に従う。メイン開発ブランチは `develop`、`master` は正式リリース用。
- 機能追加や修正は `develop` に直接コミットせず、`develop` から `feature/<内容>` ブランチを作って作業する。
- PR は `develop` に対して発行する (`gh pr create --base develop` と明示する)。
- `master` へのマージは正式リリースのときだけ行う。
- コミットメッセージは英語で、`feat:` `chore:` `refactor:` `docs:` `update:` などの接頭辞を付ける。
- バージョンを上げるときは、`project.pbxproj` の `MARKETING_VERSION` (例: 4.5.0) と `CURRENT_PROJECT_VERSION` (例: 4.5.0.0) を Debug / Release とも更新し、`ChangeLog.md` の先頭に日本語でエントリを追加する。
- リリースタグは `v4.5.0` の形式で、正式リリース時に `master` に付ける。
