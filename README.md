# HRVTracker

最新iOS・watchOS向けのプレミアムHRV（心拍変動）トラッカーです。Apple WatchがHealthKitへ記録するHRV（SDNN）をもとに、回復スコア、ベースライン差、長期トレンド、睡眠・安静時心拍・呼吸数との関係を分かりやすく可視化します。

> **医療上の注意**: HRVTrackerは医療機器ではありません。疾病の診断、治療、予防を目的とせず、体調や症状を数値より優先してください。

## 主な機能

### iOSアプリ

- **今日の回復スコア**: 100点満点のリング表示、状態ラベル、運動・睡眠・休息の具体的な「今日の過ごし方」
- **詳細解析**: 7/28/90日ベースライン、Zスコア、四分位範囲、変動係数、一貫性、14日傾き
- **相関分析**: 日別HRVと睡眠時間・安静時心拍の関係を「正/負・強さ」付きで表示、7日運動時間
- **データ信頼性**: 記録日数、測定頻度、最新性から算出した品質スコアと改善理由
- **長期推移**: 7/30/90/180日の切り替え、週平均、10週ヒートマップ、期間統計。トレンドは午前帯優先値で表示
- **洞察**: ベースライン差、トレンド、睡眠、安静時心拍、相関、データ品質を組み合わせた日本語インサイト
- **Siri/ショートカット**: 回復ダッシュボードを開くApp Shortcut
- **共有**: ローカル日付の日別CSVファイル、指標・記録件数を含むMarkdownレポートファイル。デモデータ使用時は共有物にも明記
- **背景更新**: `BGAppRefreshTask`による定期的なスナップショット更新
- **通知**: 時刻を選べる朝の確認通知。タップすると回復ダッシュボードを表示（任意）
- **プライバシー**: 外部サーバーなし。解析はデバイス上で完結
- **見やすさ**: ダーク/ライト/システム外観、VoiceOver要約、Dynamic Type、Reduce Motion、データ鮮度表示に対応

### watchOSアプリ

- 回復スコア、最新HRV、睡眠、安静時心拍のコンパクト表示
- 14日トレンドとベースライン
- データ信頼性、相関係数、運動時間の詳細ページ
- 1分間ガイド呼吸（触覚フィードバック付き、終了後にマインドフルネス記録を保存）
- 各端末がHealthKitを正として直接読み込み、端末間の健康データ同期はAppleのHealthKit同期に委譲

### ウィジェット / コンプリケーション

iOS:

- 回復スコア（小）
- HRVベースライン（中、インタラクティブ更新ボタン付き）
- HRV詳細（大、インタラクティブ更新ボタン付き）
- コンディション（中、睡眠・安静時心拍・運動・データ信頼性）
- ロック画面（ circular / rectangular / inline ）

watchOS:

- 回復スコア（circular / rectangular / inline / corner）
- HRV値（circular / rectangular / inline / corner）
- HRVトレンド（rectangular）
- 睡眠と回復（circular / rectangular / inline）

## プロジェクト構成

```text
Package.swift                      Swift Package（Core / Health / UI）
project.yml                        XcodeGenプロジェクト定義
Sources/HRVTrackerCore             ドメインモデル、統計、解析、スナップショット
Sources/HRVTrackerHealth           HealthKit読み書きレイヤー
Sources/HRVTrackerUI               共通デザインシステムと再利用コンポーネント
Apps/iOS                           iOSアプリ本体
Apps/watchOS                       watchOSアプリ本体
Extensions/iOSWidgets              iOSホーム画面・ロック画面ウィジェット
Extensions/WatchComplications      watchOSコンプリケーション
Tests/HRVTrackerCoreTests          解析ロジックの単体テスト
scripts                            XcodeGen生成・ビルド・テスト用スクリプト
```

## セットアップ

### 必要なもの

- 最新安定版Xcode
- iOS 17以降のiPhone、watchOS 10以降のApple Watch（最新OSでも動作する構成）
- Apple Developerアカウント（実機・HealthKit capability利用時）
- XcodeGen

```sh
brew install xcodegen
```

### プロジェクト生成

```sh
make project
make open
```

または:

```sh
./scripts/generate-project.sh
open HRVTracker.xcodeproj
```

`HRVTracker`スキームを選択して実行してください。プロジェクト生成後には`scripts/patch-watch-embedding.py`が自動実行され、現行Xcodeで要求されるwatchOSアプリの`PlugIns`埋め込み形式へ調整します。

### 署名とApp Group

既定のBundle IDとApp Groupは次のとおりです。

- iOS: `com.ka0923s.hrvtracker`
- iOS Widgets: `com.ka0923s.hrvtracker.widgets`
- watchOS: `com.ka0923s.hrvtracker.watchkitapp`
- watchOS Complications: `com.ka0923s.hrvtracker.watchkitapp.widgets`
- App Group: `group.com.ka0923s.hrvtracker`

Apple Developerアカウントで利用できない場合は、各TargetのBundle ID、`project.yml`内4箇所の`com.apple.security.application-groups`、`Sources/HRVTrackerCore/Models.swift`の`HRVConstants.appGroupIdentifier`を同じ命名規則で変更してください。生成済み`.entitlements`を直接編集すると`make project`時に元へ戻るため、必ず`project.yml`側を変更します。

## ビルドとテスト

通常の検証はローカルXcode / xcodebuildで行います。

```sh
make validate # 署名・権限・Bundle ID・Privacy Manifestなどの静的確認
make build
make test    # validateを実行してからxcodebuildテスト
```

GitHub Actionsには手動トリガー専用の`Build unsigned IPA`だけがあります。macOS runnerでプロジェクト生成・Release archive・IPA化を行い、`HRVTracker-unsigned-ipa` artifactを14日間保存します。同じ処理はmacOS上で`./scripts/build-unsigned-ipa.sh`でも実行できます。自動push/pull_request実行はありません。

このIPAはApple証明書では署名されていませんが、Sideloadlyなどの再署名ツールが引き継げるよう、HealthKitとApp Groupのentitlementsをad-hoc署名へ埋め込んでいます。古いIPAをインストール済みの場合は削除してから最新artifactを再署名・インストールしてください。再署名後もHealthKit許可画面が出ない場合は、provisioning profileにHealthKit/App Groups capabilityが含まれていません。確実な実機検証にはXcodeからの署名済みビルドまたはTestFlight/署名済み配布を使ってください。

LinuxではAppleフレームワーク依存ターゲットを除外し、Core解析ロジックだけを次で検証できます。

```sh
swift test
```

注意: シミュレーターでは実際のApple Watch由来HRVを十分に再現できません。HealthKit実データ検証は実機iPhone + Apple Watchで行ってください。UI確認にはアプリ内の「デモデータで見る」を利用できます。デモ表示中は画面と共有CSV/レポートで実測値と区別できます。

### HealthKit署名を使えない場合の手動取り込み

無料再署名などでHealthKit entitlementが無効化されたビルドでも、アプリ内の「設定 → 書き出しデータ取り込み」から実データを解析できます。ヘルスケアAppで「すべてのヘルスケアデータを書き出す」を選び、ファイルAppで`export.zip`を展開して`apple_health_export/export.xml`を取り込んでください。HRV・睡眠・安静時心拍・呼吸数・運動・マインドフルネスをデバイス上で解析します。手動取り込みのため自動更新ではなく、最新化には再書き出しと再取り込みが必要です。

## App Store提出前チェックリスト

- `make project`でプロジェクトを再生成し、`HRVTracker` / `HRVTrackerWatch`の各Targetで署名とHealthKit capabilityを確認
- 実機iPhone + Apple WatchでHealthKit許可、HRV更新、呼吸セッション保存、iPhoneとApple WatchでのHealthKit表示を確認
- ホーム画面・ロック画面ウィジェットとwatchOSコンプリケーションの追加、インタラクティブ更新、データなし表示を確認
- プライバシー設定でHealthKitデータタイプと用途説明が一致していることを確認
- App Store Connectでは医療機器ではなくウェルネス参考値であることを説明文に明記

## データ処理とプライバシー

- HealthKitから読み込むデータ: HRV（SDNN）、安静時心拍、呼吸数、睡眠、運動、マインドフルネス
- HealthKitへ書き込むデータ: ガイド呼吸終了後のマインドフルネスセッション
- 外部サーバー、アナリティクスSDK、広告SDKは未使用
- ウィジェット共有にはApp Group内のローカルスナップショットのみ使用
- `PrivacyInfo.xcprivacy`を同梱

## 回復スコアの考え方

回復スコアは医療指標ではなく、次の要素を組み合わせたウェルネス用の参考値です。

- 最新日のHRV（午前4〜10時の記録を優先）と28日ベースラインの差
- 28日分布に対するZスコア
- 14日トレンドの傾き
- 日別変動性ペナルティ

生のHRV値は年齢、体質、測定時間、薬剤、睡眠、運動、ストレスなどに影響されます。他人の値ではなく、自分のベースラインからの変化を重視してください。
