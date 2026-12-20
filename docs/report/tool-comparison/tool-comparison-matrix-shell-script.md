# Tool Comparison Matrix (Shell Script)

Shell Script に特化したツール選定の判断材料。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| ---------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-20 | 全般最新化: 評価ルールに合わせて `ドキュメント` / `提供形態` / `主用途` / `実行例` / `最新版` 行と Guidelines 必須項目を追加。shellcheck v0.12.0 (2026-12-02、`--files-from`・EditorConfig の `shellcheck.*` キー・SC2336〜SC2341 追加) と shfmt v3.15.0 (2026-12-01、`-bl`・EditorConfig fallback・`-ln posix` で `[[` 等を拒否) を各 CHANGELOG で確認。beautysh v6.4.3 (2026-03-12) と提供元を確認。Test Framework セクション追加 (bats-core vs ShellSpec)。bats-core v1.14.0 (2026-07-21)、ShellSpec の最新リリース 0.28.1 (2021-01-11)・最終コミット 2024-09-12 を GitHub タグ / コミットで確認。追加候補 shellharden (MPL-2.0、v4.3.2) は表に未追加。実行速度の比較は未検証 |
| 2026-05-21 | History セクション追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                           |
| 2026-05-11 | 初版作成。shfmt / shellcheck / beautysh を比較                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   |

## Format / Lint: beautysh vs shellcheck vs shfmt

| 比較項目           | beautysh                                                           | shellcheck                                                                                  | shfmt                                                                      |
| ------------------ | ------------------------------------------------------------------ | ------------------------------------------------------------------------------------------- | -------------------------------------------------------------------------- |
| 提供元             | lovesegfault (Bernardo Meurer)                                     | Vidar Holen                                                                                 | mvdan (Daniel Martí)                                                       |
| リポジトリ         | [lovesegfault/beautysh](https://github.com/lovesegfault/beautysh)  | [koalaman/shellcheck](https://github.com/koalaman/shellcheck)                               | [mvdan/sh](https://github.com/mvdan/sh)                                    |
| ドキュメント       | [README (GitHub)](https://github.com/lovesegfault/beautysh#readme) | [shellcheck.net](https://www.shellcheck.net/)                                               | [README (GitHub)](https://github.com/mvdan/sh#readme)                      |
| ライセンス         | MIT                                                                | GPL-3.0                                                                                     | BSD-3-Clause                                                               |
| 提供形態           | PyPI                                                               | 単一バイナリ / OS パッケージ / Docker                                                       | 単一バイナリ / `go install` / OS パッケージ / Docker                       |
| 主用途             | フォーマッター                                                     | 静的解析 (Lint)                                                                             | フォーマッター (パーサ・インタプリタの Go ライブラリも提供)                |
| 実行例             | `beautysh script.sh`                                               | `shellcheck script.sh`                                                                      | `shfmt -d -s -i 4 script.sh`                                               |
| 最新版             | v6.4.3 (2026-03-12)                                                | v0.12.0 (2026-12-02)                                                                        | v3.15.0 (2026-12-01)                                                       |
| 実装言語           | Python                                                             | Haskell                                                                                     | Go                                                                         |
| 対応シェル         | Bash                                                               | sh / bash / dash / ksh / busybox sh                                                         | POSIX Shell / Bash / Zsh / mksh                                            |
| 自動修正           | ✅                                                                 | ⚠️ (一部のみ。`-f diff` で修正差分を出力)                                                   | ✅                                                                         |
| バグ検出           | ❌                                                                 | ✅ (未定義変数、引用漏れ等)                                                                 | ❌                                                                         |
| POSIX 準拠チェック | ❌                                                                 | ✅ (`--shell=sh` で bashism を警告)                                                         | ⚠️ `-ln posix` でパース時に非 POSIX 構文を拒否 (v3.15.0 で `[[` 等も拒否)  |
| EditorConfig 対応  | -                                                                  | ✅ (v0.12.0 で `shellcheck.*` キーに対応)                                                   | ✅ (v3.15.0 で `$XDG_CONFIG_HOME/shfmt/editorconfig` の fallback に対応)   |
| aqua / mise 提供   | -                                                                  | ✅ (`aqua:koalaman/shellcheck`)                                                             | ✅ (`aqua:mvdan/sh`)                                                       |
| 本リポジトリ       | 未採用                                                             | 0.12.0 を mise で導入。pre-commit (local hook) と `ci-shell-script.yaml` (reviewdog) で実行 | 3.15.0 を mise で導入。pre-commit で `shfmt -w -s -i 4 -ci -bn -sr` を実行 |

出典 (2026-12-20 時点): 各リポジトリの CHANGELOG / README / LICENSE / man page、GitHub タグの日付。

### Guidelines

**→ shfmt + shellcheck を併用する。** shfmt でフォーマット統一、shellcheck でバグ検出。役割が異なるため両方導入してコード品質を担保する。

- 選定方針: フォーマットと静的解析は責務が異なるため、それぞれ 1 ツールを選ぶ。単一バイナリで導入でき、CI と pre-commit で同じバージョン・設定を使えるものを優先する
- 採用条件:
  - shfmt: Bash / POSIX sh / Zsh / mksh のスクリプトを統一フォーマットにしたい場合。v3.15.0 で `-bl` (`{`・`then`・`do` を次行に置くスタイル) を追加
  - shellcheck: シェルスクリプトを CI でレビューする全てのケース。v0.12.0 で `--files-from`、`source` 先を含めないデータフロー解析 (`--extended-analysis=local`)、pipefail 下の `grep -q` 警告 (SC2337) 等を追加
- 不採用条件:
  - beautysh: shfmt の代替だが、POSIX 準拠チェック非対応・Python 依存のため、shfmt を導入できる環境では採用しない
- 併用条件: shfmt (整形) と shellcheck (静的解析) は常に併用する。actionlint はワークフローの `run:` を shellcheck で検証するため、同じ shellcheck を mise で共有する
- 更新条件: shellcheck / shfmt のマイナー以上のリリース時。shfmt v3.15.0 はフォーマット結果が変わる修正 (heredoc・コメント・インデント) を含むため、更新時は全ファイルを再整形して差分を確認する
- 追加候補: shellharden (MPL-2.0、最新 v4.3.2) はクォート付与を中心に ShellCheck 準拠へ書き換えるツール。表には含めず、shellcheck の自動修正不足が問題化した場合に評価する

## Test Framework: bats-core vs ShellSpec

| 比較項目     | bats-core                                                      | ShellSpec                                                          |
| ------------ | -------------------------------------------------------------- | ------------------------------------------------------------------ |
| 提供元       | bats-core contributors                                         | Koichi Nakashima                                                   |
| リポジトリ   | [bats-core/bats-core](https://github.com/bats-core/bats-core)  | [shellspec/shellspec](https://github.com/shellspec/shellspec)      |
| ドキュメント | [bats-core.readthedocs.io](https://bats-core.readthedocs.io/)  | [shellspec.info](https://shellspec.info/)                          |
| ライセンス   | MIT                                                            | MIT                                                                |
| 提供形態     | Bash スクリプト                                                | シェルスクリプト                                                   |
| 主用途       | Bash 向け TAP 準拠テスト                                       | POSIX シェル全般向け BDD テスト                                    |
| 実行例       | `bats test/`                                                   | `shellspec`                                                        |
| 最新版       | v1.14.0 (2026-07-21)                                           | 0.28.1 (2021-01-11)。最終コミット 2024-09-12                       |
| 対象シェル   | Bash                                                           | dash / bash / ksh / mksh / zsh ほか POSIX シェル                   |
| 出力形式     | pretty / tap / junit / 独自 formatter                          | 未確認                                                             |
| 並列実行     | ⚠️ `--jobs` (GNU parallel または shenwei356/rush が必要)       | ✅ (README 記載)                                                   |
| カバレッジ   | ❌ (組み込みなし)                                              | ✅ Kcov 連携                                                       |
| モック       | ❌ (組み込みなし)                                              | ✅ Function-based / Command-based mock                             |
| 保守状況     | 活発 (v1.14.0 で `--errexit`、CI 向け pretty formatter を追加) | ⚠️ 2021-01 以降リリースなし                                        |
| 本リポジトリ | 1.14.0 と rush 0.11.1 を mise で導入 (`.bats` 211 ファイル)    | `ci-shell-script.yaml` が ShellSpec テスト検出時のみ 0.28.1 を導入 |

出典 (2026-12-20 時点): 各リポジトリの README / CHANGELOG / docs / LICENSE、GitHub タグの日付。

### Guidelines

**→ bats-core を採用する。** 活発に保守され、TAP / JUnit 出力で CI に統合しやすい。Bash 中心のスクリプト群に適合する。

- 選定方針: 保守が継続しているか、CI のレポート形式 (TAP / JUnit) に対応するかを優先する
- 採用条件 (bats-core): テスト対象が Bash スクリプトで、TAP / JUnit 出力を CI で集約したい場合。並列実行には GNU parallel か rush を併せて導入する
- 不採用条件 (ShellSpec): 2021-01 以降リリースがないため新規採用はしない。Bash 以外の POSIX シェル (dash / ksh 等) が対象で、カバレッジ (Kcov) やモックが必須の場合のみ、保守リスクを受け入れて検討する
- 併用条件: 既存の ShellSpec テストを持つリポジトリでは移行まで並存させる (本リポジトリの reusable workflow は両方を検出して実行する)
- 更新条件: ShellSpec のリリース再開、または bats-core の保守停止が確認された場合に再評価する
