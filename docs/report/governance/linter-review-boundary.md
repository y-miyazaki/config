# Linter とレビューの境界ポリシー

本書は instructions と skills の保守における境界ポリシーを定義する。
lint 設定が機械検出可能な問題をすでにカバーしている場合に、レビュー指針が重複することを防ぐ。

## 対象範囲

- 適用対象:
  - instructions
  - skills
  - instructions/skills が使うレビューチェックリストと参照資料
- 汎用のレビュー/出力標準は定義しない。

## 基本ルール

有効化済みの linter がすでに検出・強制している内容を繰り返すだけのレビュー指針は追加しない。

レビュー指針は、人間の判断が必要な次のような関心事のために残す。

- アーキテクチャと設計意図
- トレードオフの評価とリスク
- 所有権の境界と責務
- ドメインの正しさと運用への影響

## 判定基準

レビュー項目を追加または編集するときは、記述する前に分類する。

1. Linter がカバーする (機械検出可能)

- 設定済みの linter で、十分なシグナル品質をもって完全に検出できる場合は、レビュールールとして追加しない。

2. 判断が必要 (人間による評価)

- 文脈、意図、またはトレードオフの評価が必要な場合は、レビュールールとして残す。

3. 混在

- linter が問題の一部しか検出しない場合は、判断が必要な部分だけをレビュー指針に残す。

## instructions と skills 更新のワークフロー

1. 追加または変更する指針の候補を特定する。
2. 現在の lint 設定がすでにそれをカバーしているか確認する。
3. linter がカバーしている場合は、機械的なルールそのものをレビュー指針から削除する。
4. 判断が必要な側面だけを残して文書化する。
5. 文言が純粋に機械的な置換を指示していないことを確認する。

## 例

- 推奨: "Are synchronization boundaries and ownership rules explicit?"
- 非推奨: 設定済みの linter がすでに機械的な修正提案を出している場合の "Replace X with Y"。

- 推奨: "Is context ownership explicit across boundaries?"
- 非推奨: linter が検出するトークンレベルのパターンをそのまま写すだけのチェックリスト項目。

## 検証

ポリシー更新の場合:

```bash
markdownlint-cli2 "docs/**/*.md"
```

Go の lint 境界チェックの場合:

```bash
golangci-lint help linters --json > tmp/golangci-linters.json
golangci-lint config verify --config .golangci.yaml
```
