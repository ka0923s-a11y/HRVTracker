# HRVTracker

最新iOS・watchOS向けのプレミアムHRV（心拍変動）トラッカーです。Apple WatchがHealthKitへ記録するHRV（SDNN）をもとに、回復スコア、ベースライン差、長期トレンド、睡眠・安静時心拍・呼吸数との関係を分かりやすく可視化します。

> **医療上の注意**: HRVTrackerは医療機器ではありません。疾病の診断、治療、予防を目的とせず、体調や症状を数値より優先してください。

## 主な機能

### iOSアプリ

- **今日の回復スコア**: 100点満点のリング表示、状態ラベル、行動ガイダンス
- **詳細解析**: 7/28/90日ベースライン、Zスコア、四分位範囲、変動係数、一貫性、14日傾き
- **長期推移**: 7/30/90/180日の切り替え、週平均、期間統計
- **洞察**: ベースライン差、トレンド、睡眠、安静時心拍を組み合わせた日本語インサイト
- **共有**: 日別CSV、Markdown詳細レポート
- **背景更新**: `BGAppRefreshTask`による定期的なスナップショット更新
- **通知**: 朝の回復スコア通知（任意）
- **プライバシー**: 外部サーバーなし。解析はデバイス上で完結

### watchOSアプリ

- 回復スコア、最新HRV、睡眠、安静時心拍のコンパクト表示
- 14日トレンドとベースライン
- 1分間ガイド呼吸（終了後にマインドフルネス記録を保存）
- iPhoneとの`WatchConnectivity`スナップショット同期

### ウィジェット / コンプリケーション

iOS:

- 回復スコア（小）
- HRVベースライン（中、インタラクティブ更新ボタン付き）
- HRV詳細（大、インタラクティブ更新ボタン付き）
- ロック画面（ circular / rectangular / inline ）

watchOS:

- 回復スコア（circular / rectangular / inline / corner）
- HRV値（circular / rectangular / inline / corner）
- HRVトレンド（rectangular）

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

`HRVTracker`スキームを選択して実行してください。

### 署名とApp Group

既定のBundle IDとApp Groupは次のとおりです。

- iOS: `com.ka0923s.hrvtracker`
- iOS Widgets: `com.ka0923s.hrvtracker.widgets`
- watchOS: `com.ka0923s.hrvtracker.watchkitapp`
- watchOS Complications: `com.ka0923s.hrvtracker.watchkitapp.widgets`
- App Group: `group.com.ka0923s.hrvtracker`

Apple Developerアカウントで利用できない場合は、各TargetのBundle ID、`project.yml`内4箇所の`com.apple.security.application-groups`、`Sources/HRVTrackerCore/Models.swift`の`HRVConstants.appGroupIdentifier`を同じ命名規則で変更してください。生成済み`.entitlements`を直接編集すると`make project`時に元へ戻るため、必ず`project.yml`側を変更します。

## ビルドとテスト

GitHub Actionsは**使用しません**。検証はローカルXcode / xcodebuildで行います。

```sh
make build
make test
```

注意: シミュレーターでは実際のApple Watch由来HRVを十分に再現できません。HealthKit実データ検証は実機iPhone + Apple Watchで行ってください。UI確認にはアプリ内の「デモデータで見る」を利用できます。

## データ処理とプライバシー

- HealthKitから読み込むデータ: HRV（SDNN）、心拍、安静時心拍、呼吸数、睡眠、マインドフルネス
- HealthKitへ書き込むデータ: ガイド呼吸終了後のマインドフルネスセッション
- 外部サーバー、アナリティクスSDK、広告SDKは未使用
- ウィジェット共有にはApp Group内のローカルスナップショットのみ使用
- `PrivacyInfo.xcprivacy`を同梱

## 回復スコアの考え方

回復スコアは医療指標ではなく、次の要素を組み合わせたウェルネス用の参考値です。

- 最新日のHRVと28日ベースラインの差
- 28日分布に対するZスコア
- 14日トレンドの傾き
- 日別変動性ペナルティ

生のHRV値は年齢、体質、測定時間、薬剤、睡眠、運動、ストレスなどに影響されます。他人の値ではなく、自分のベースラインからの変化を重視してください。
