# Golangci-lint 保守ワークフロー

本書は `.golangci.yaml` を保守するための将来向けワークフローを定義する。
linter 設定の更新、レビュー、検証の方法に関するポリシーであり、過去の編集の変更履歴ではない。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| ---------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-21 | 本文を日本語化 (内容の変更なし)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| 2026-12-20 | 公式 changelog を権威ある参照として追加し、changelog 確認ステップを追加した (Stage 1)。golangci-lint v2.12.0-v2.16.0 の changelog エントリ (gomodguard_v2, exhaustruct_v5, exhaustive のオプション名変更, govet modernize の名称変更) に基づき、`_vN` 置換 linter、非推奨の settings キー、名称変更されたサブアナライザーの整理ルールを追加した (Stage 3)。CLI リファレンスに `config verify` が載っていることを確認した。未確認: `help linters --json` が引き続きサポートされるか (CLI リファレンスは `--json` を `golangci-lint linters` にのみ記載しているが、設定ファイルのドキュメントは引き続き `help linters --json` を使用している) |
| 2026-05-24 | 初版作成 (日付はこのファイルの git 履歴に基づく)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |

## 対象範囲

- 対象ファイル: `.golangci.yaml`
- 権威ある参照:
  - https://golangci-lint.run/docs/configuration/file/
  - https://golangci-lint.run/docs/linters/configuration/
  - https://golangci-lint.run/docs/product/changelog/

## 原則

- 変更は最小限にし、レビュー可能な範囲に保つ。
- 明示的なマーカーは変更した行にのみ付ける:
  - `(Deprecated)`
- `linters.settings` のエントリは root 配下で A-Z 順に保つ。
- 古い設定を残さない:
  - linter が現行の公式ドキュメントに存在しない場合は、`linters.enable` と `linters.settings` の両方から削除する。

## ワークフロー

1. 現在の linter セットを調査する。
2. 対象の各 linter を `enable`、`comment out`、`remove`、`deprecated` のいずれかに分類する。
3. `linters.enable` の更新を適用し、マーカーは変更した行にのみ付ける。
4. `linters.settings` の更新を A-Z 順で適用する。
5. サポートされない linter を両セクションから 1 行ずつ削除する。
6. 確定する前に検証ゲートを実行する。

### Stage 1: 調査

- インストール済みバイナリからローカルの権威ある一覧を取得する。
- 同じ情報源から非推奨の状態を確認する。
- 旧バージョンから新バージョンまでのすべてのバージョンについて、公式 changelog を読む。マイナーリリースでは linter の追加や削除を伴わずに settings キーやサブアナライザーの名称も変更され、linter 一覧にはこれらの変更が表れない。

### Stage 2: 編集

- `linters.enable` を先に更新し、次に `linters.settings` を更新する。
- 公式ドキュメントに設定可能な項目がない linter の場合:
  - スキーマを壊す YAML キーを追加しない。
  - 追跡性が必要なら、`linters.settings` にコメントアウトしたプレースホルダーを追加する。

### Stage 3: 整理

- 不明または廃止済みの linter を次から削除する:
  - `linters.enable`
  - `linters.settings`
- 非推奨の linter には `linters.enable` で `(Deprecated)` を付ける。
- linter がバージョン付きの後継に置き換えられた場合 (例: v2.13.0 の `exhaustruct` -> `exhaustruct_v5`、v2.2.0 の `wsl` -> `wsl_v5`)、キーをそのままコピーせず、後継の新しい設定形式へ settings を移行する。
- 非推奨の settings キーは、部分的に動作する場合でも置き換える (例: v2.15.0 の `exhaustive` のキー名変更)。
- 名称変更または削除されたサブアナライザー名を更新する。追跡性のために残したコメントアウト済みエントリも含む (例: v2.13.0 の govet `modernize`: `fmtappendf` は削除、`waitgroup` は `waitgroupgo` に名称変更)。

## 判断ルール

- 明確な正味の価値があり、ノイズが許容範囲である場合にのみ linter を有効化する。
- 影響が不確かな候補はコメントアウトのままにする。
- 非推奨の linter には、保守されている代替を優先する。
- 明示的に計画されていない限り、広範で即時のリファクタリングを必要とするルールセットの導入は避ける。

## 検証ゲート

保守変更のたびに、以下のコマンドをすべて実行する。

```bash
golangci-lint help linters --json > tmp/golangci-linters.json
golangci-lint config verify --config .golangci.yaml
git diff --check -- .golangci.yaml
```

任意の確認:

```bash
jq -r '.[].name' tmp/golangci-linters.json | sort
```

完了条件:

- `golangci-lint config verify` が成功する。
- `git diff --check` のエラーがない。
- マーカーが変更した行にのみ付いている。
- `linters.settings` の並び順が保たれている。

## 運用上の注意

- golangci-lint のバージョンが変わるたびに、このワークフローを再実行する。
- 本書はポリシーとして扱う。プロジェクト固有の有効化/無効化の判断は、PR の説明または issue の議論に記載する。
- レビュアー/instructions の境界ルールは [linter-review-boundary.md](../governance/linter-review-boundary.md) で定義している。
