# 終電パズル / Last Train Puzzle

23:59の駅で、乗客の切符に合う3つのホームをタップ。残り30秒の中で、できるだけ多くの乗客を案内します。色だけでなく月・星・太陽の記号と地名で識別できます。正解100点＋連続ボーナス（最大200点）、誤選択は2秒減少しコンボが途切れます。スコア、最高コンボ、乗客数、ミス、端末内ベストと即リトライ。ネットワーク、アカウント、課金なし。

## 起動
- Xcode 26以降（既存環境で開発）、iOS 17以降。
- `LastTrainPuzzle.xcodeproj` を開き、`LastTrainPuzzle` scheme、iPhone Simulator を選択、Run（⌘R）。シミュレータ上のビルドは署名不要。
- CLI: `xcodebuild -project LastTrainPuzzle.xcodeproj -scheme LastTrainPuzzle -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build`
- エンジンのテスト: `swift test`（Swift 6以上）。

`App/` はSwiftUIとCanvasのオリジナルUI、`Sources/TrainCore/` は決定論的な状態ロジック、`Tests/` は独立ユニットテスト。ゲーム状態はネットに送らず、個人ベストのみAppStorageに保存。背景にしても制限時間は進みます。実在鉄道の名称・ロゴ・音源なし。
