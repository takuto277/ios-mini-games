# 終電パズル / Last Train Puzzle

新宿駅をモデルにした、30秒の終電案内ゲーム。動く乗客は最初「埼玉方面？」などと話し、近づくと「大宮へ！」と判明します。行き先・停車駅・残り座席・発車秒数を見て、乗客をタップ→列車をタップ、または乗客を列車へドラッグ。混雑時は「次の乗客」でも選べます。池袋や大宮など複数の正解がある場合もあります。ゲーム内では近い方向と表示された対象駅のみ正解扱い（山手線の反対回りの遠回りや表示外駅は対象外）。残り3秒未満には新しい乗客は登場しません。発車後は列車が入れ替わり、行き先方向が変わることも。放置すると乗客は自動的に走り込んで誤乗する場合があります。満員・発車中は別の列車を選び直せます。先読み120点、判明後100点、連続ボーナス最大100点。自力正解25点、乗り違い−50点、乗り遅れ−20点（ゲーム終了時の未案内含む、0点未満なし）。終電までに救出数・ベストを伸ばそう！

## 起動
- Xcode 26以降（既存環境で開発）、iOS 17以降。
- `LastTrainPuzzle.xcodeproj` を開き、`LastTrainPuzzle` scheme、iPhone Simulator を選択、Run（⌘R）。シミュレータでは署名不要。
- CLI: `xcodebuild -project LastTrainPuzzle.xcodeproj -scheme LastTrainPuzzle -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build`
- 純粋コアのテスト: `swift test`（Swift 6以上）。
- 公式Simulator UIテスト: XcodeのTest（⌘U）で開始→タップ/ドラッグ→スコア→完了/再開。テスト対象は専用アプリのみ。

`App/` はSwiftUI + Canvasの原創図解、`Sources/TrainCore/` は決定論的なイベント駆動の状態、`Tests/` は単体テスト。ゲーム状態はネットに送らず、新バージョンの自己ベストのみAppStorageでローカル保存。背景中も単調時計で時間が進みます。外部素材、アカウント、課金、広告、音楽なし。ホームは架空A〜Dであり、発車時刻・容量・列車の入替規則・自動乗車行動はゲーム用。**実際の乗換案内、終電時刻、旅程を保証しません。**

## 路線・方向設定の根拠
2026-12-26確認。表示した停車駅はゲームの問題に使う一部のみ。実際は他駅にも停車し、反対方向や乗換経路、列車種別で異なります。
- [JR東日本 新宿駅の方向別時刻表](https://timetables.jreast.co.jp/timetable/list0866.html)：山手線内・外、埼京線大宮方面、湘南新宿ライン北・南、中央総武各停東。実在ホーム番号を流用しない。
- [普通 埼京線 新宿→大宮](https://timetables.jreast.co.jp/2701/train/080/081151.html)、[普通 湘南新宿ライン 小金井方面](https://timetables.jreast.co.jp/2701/train/110/112861.html)、[普通 湘南新宿ライン 大船方面](https://timetables.jreast.co.jp/2701/train/035/035501.html)、[各停 中央総武 中野→千葉](https://timetables.jreast.co.jp/2701/train/165/168271.html)。
- ロゴ・公式画像・公式時刻表データの複製はしていません。ゲームグラフィックはコードによるオリジナル。
