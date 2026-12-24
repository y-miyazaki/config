# Tool Comparison Matrix (Python)

Python 開発に特化したツール選定の判断材料。評価基準は [Tool Comparison Evaluation Rules](tool-comparison-evaluation-rules.md) に従う。

各分野の結論は、次の規模の区分と必要性で条件を分ける。

| 規模 | 目安                                                                 |
| ---- | -------------------------------------------------------------------- |
| 小   | 単体スクリプトが中心で、実行時の外部依存がほぼ無く、保守者が少ない   |
| 中   | パッケージとしてモジュールを分割し、外部依存があり、複数人で保守する |
| 大   | 大きなコードベース、または複数のパッケージを複数チームで保守する     |

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                       |
| ---------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-24 | 初版作成。最新リリースとライセンス区分を GitHub API で確認した。mypy / Flake8 / pytest-cov の日付はタグのコミット日である。pyright / basedpyright / mypy / Flake8 の MIT と uv の MIT 併用は、各リポジトリのライセンスファイルで確認した。型チェッカーの特徴は各 README で確認した (性能値は提供元の公称で未検証)。判定手順を適用し、結果は「判定記録」に記載した。mutmut 3.10.0 がファイルパス読み込みの構成で mutant を照合できないことを実行して確認した。mutmut のパッケージ構成での動作は未確認である |

## Linter / Formatter: Black vs Flake8 vs Pylint vs Ruff

| 比較項目     | Black                                                                     | Flake8                                                            | Pylint                                                                      | Ruff                                                |
| ------------ | ------------------------------------------------------------------------- | ----------------------------------------------------------------- | --------------------------------------------------------------------------- | --------------------------------------------------- |
| 提供元       | Python Software Foundation                                                | PyCQA                                                             | Pylint 開発チーム                                                           | Astral                                              |
| リポジトリ   | [psf/black](https://github.com/psf/black)                                 | [PyCQA/flake8](https://github.com/PyCQA/flake8)                   | [pylint-dev/pylint](https://github.com/pylint-dev/pylint)                   | [astral-sh/ruff](https://github.com/astral-sh/ruff) |
| ドキュメント | [black.readthedocs.io/en/stable](https://black.readthedocs.io/en/stable/) | [flake8.pycqa.org/en/latest](https://flake8.pycqa.org/en/latest/) | [pylint.readthedocs.io/en/stable](https://pylint.readthedocs.io/en/stable/) | [docs.astral.sh/ruff](https://docs.astral.sh/ruff/) |
| ライセンス   | MIT                                                                       | MIT                                                               | GPL-2.0                                                                     | MIT                                                 |
| 最新リリース | 26.12.0 (2026-12-06)                                                      | 7.5.0 (2026-10-28)                                                | v4.2.1 (2026-12-20)                                                         | 0.17.8 (2026-12-17)                                 |
| Lint         | ❌                                                                        | ✅                                                                | ✅                                                                          | ✅                                                  |
| Format       | ✅                                                                        | ❌                                                                | ❌                                                                          | ✅                                                  |

### Guidelines

**→ [標準] Ruff を採用する。** Lint と Format を 1 つのツールと設定で扱える。

- 選定方針: Lint と Format を少ないツールと設定で扱えるものを優先する
- 採用条件: 小規模から、具体的な不具合が無くても導入してよい
- 不採用条件: Black / Flake8 は Ruff と責務が重複する。Pylint は Ruff に無いルールが必須でない限り追加しない
- 併用条件: 型検査が必要な場合は型チェッカーを併用する
- 更新条件: Ruff のマイナー更新時

## 型チェッカー: basedpyright vs mypy vs pyright vs ty

| 比較項目        | basedpyright                                                          | mypy                                                                    | pyright                                                             | ty                                              |
| --------------- | --------------------------------------------------------------------- | ----------------------------------------------------------------------- | ------------------------------------------------------------------- | ----------------------------------------------- |
| 提供元          | DetachHead                                                            | Python (GitHub org)                                                     | Microsoft                                                           | Astral                                          |
| リポジトリ      | [DetachHead/basedpyright](https://github.com/DetachHead/basedpyright) | [python/mypy](https://github.com/python/mypy)                           | [microsoft/pyright](https://github.com/microsoft/pyright)           | [astral-sh/ty](https://github.com/astral-sh/ty) |
| ドキュメント    | [docs.basedpyright.com](https://docs.basedpyright.com)                | [mypy.readthedocs.io/en/stable](https://mypy.readthedocs.io/en/stable/) | [microsoft.github.io/pyright](https://microsoft.github.io/pyright/) | [docs.astral.sh/ty](https://docs.astral.sh/ty/) |
| ライセンス      | MIT                                                                   | MIT                                                                     | MIT                                                                 | MIT                                             |
| 最新リリース    | v1.40.3 (2026-12-23)                                                  | v2.5.0 (2026-12-15)                                                     | 1.1.414 (2026-09-09)                                                | 1.5.0 (2026-12-17)                              |
| 特徴            | pyright のフォーク。検査の追加と改良                                  | 段階的型付け前提。daemon mode で差分検査                                | 型の仕様に準拠。大規模コード向け                                    | Rust 製。高速と部分的な型付けへの対応を掲げる   |
| Language server | ✅                                                                    | ❌                                                                      | ✅                                                                  | ✅                                              |

### Guidelines

**→ [条件付] ty を採用する。** 指摘の継続的な仕分けと型注釈が必要なため、中規模以上で導入する。

- 選定方針: 誤検出の調整コストが、型の誤りを防ぐ効果を上回らないものを選ぶ
- 採用条件: 中規模以上で、モジュール間の呼び出しや複数人の変更がある場合。mypy のプラグインに依存するライブラリを使う場合は、ty に代えて mypy を選ぶ
- 不採用条件: 小規模で型の誤りに起因する不具合が無く、指摘を継続して処理する担当がいない場合
- 併用条件: Ruff と併用する。型チェッカーは 1 つに絞る
- 更新条件: 規模の区分が上がった時、型の誤りに起因する不具合が発生した時、候補のメジャー更新時

## テストとカバレッジ: coverage.py vs pytest vs pytest-cov

| 比較項目     | coverage.py                                                       | pytest                                                          | pytest-cov                                                                          |
| ------------ | ----------------------------------------------------------------- | --------------------------------------------------------------- | ----------------------------------------------------------------------------------- |
| 提供元       | coveragepy                                                        | pytest-dev                                                      | pytest-dev                                                                          |
| リポジトリ   | [coveragepy/coveragepy](https://github.com/coveragepy/coveragepy) | [pytest-dev/pytest](https://github.com/pytest-dev/pytest)       | [pytest-dev/pytest-cov](https://github.com/pytest-dev/pytest-cov)                   |
| ドキュメント | [coverage.readthedocs.io](https://coverage.readthedocs.io)        | [docs.pytest.org/en/stable](https://docs.pytest.org/en/stable/) | [pytest-cov.readthedocs.io/en/latest](https://pytest-cov.readthedocs.io/en/latest/) |
| ライセンス   | Apache-2.0                                                        | MIT                                                             | MIT                                                                                 |
| 最新リリース | 7.18.0 (2026-11-29)                                               | 9.2.0 (2026-10-27)                                              | v7.1.0 (2026-03-21)                                                                 |
| 主用途       | カバレッジ計測                                                    | テスト実行                                                      | pytest からのカバレッジ計測                                                         |

### Guidelines

**→ [標準] pytest を採用する。[条件付] pytest-cov はカバレッジの閾値や推移を管理する場合に追加する。**

- 選定方針: テスト実行を 1 つのランナーに統一する
- 採用条件: pytest は規模を問わない。pytest-cov は中規模以上で、CI の閾値や推移を管理する場合
- 不採用条件: 計測値を使う運用が無い場合は pytest-cov を追加しない
- 併用条件: pytest-cov は coverage.py を利用する。サブプロセスで実行するコードの計測には追加設定が必要になる
- 更新条件: カバレッジの閾値管理が必要になった時

## パッケージ管理: PDM vs pip-tools vs Poetry vs uv

| 比較項目     | PDM                                                   | pip-tools                                                                         | Poetry                                                          | uv                                              |
| ------------ | ----------------------------------------------------- | --------------------------------------------------------------------------------- | --------------------------------------------------------------- | ----------------------------------------------- |
| 提供元       | pdm-project                                           | Jazzband                                                                          | python-poetry                                                   | Astral                                          |
| リポジトリ   | [pdm-project/pdm](https://github.com/pdm-project/pdm) | [jazzband/pip-tools](https://github.com/jazzband/pip-tools)                       | [python-poetry/poetry](https://github.com/python-poetry/poetry) | [astral-sh/uv](https://github.com/astral-sh/uv) |
| ドキュメント | [pdm-project.org](https://pdm-project.org)            | [pip-tools.readthedocs.io/en/latest](https://pip-tools.readthedocs.io/en/latest/) | [python-poetry.org/docs](https://python-poetry.org/docs/)       | [docs.astral.sh/uv](https://docs.astral.sh/uv/) |
| ライセンス   | MIT                                                   | BSD-3-Clause                                                                      | MIT                                                             | MIT / Apache-2.0                                |
| 最新リリース | 2.30.0 (2026-12-22)                                   | v7.7.0 (2026-11-16)                                                               | 2.5.3 (2026-12-08)                                              | 0.14.0 (2026-12-17)                             |

### Guidelines

**→ [条件付] 実行時の外部依存がある場合に uv を採用する。**

- 選定方針: 依存の量に見合う管理だけを導入する
- 採用条件: 実行時の外部依存がある場合は、uv のプロジェクト管理とロックファイルを使う
- 不採用条件: 実行時の外部依存が無い小規模では `pyproject.toml` やロックファイルを増やさない。PDM / pip-tools / Poetry は uv と責務が重複するため、既存の運用を移行しない理由がある場合に限る
- 併用条件: CLI ツールのバージョン固定にバージョン管理ツールを使う場合は、役割を分ける
- 更新条件: 実行時の依存を追加した時

## セキュリティ: Bandit vs pip-audit vs Ruff (`S` ルール)

| 比較項目     | Bandit                                                                      | pip-audit                                                         | Ruff (`S` ルール)                                               |
| ------------ | --------------------------------------------------------------------------- | ----------------------------------------------------------------- | --------------------------------------------------------------- |
| 提供元       | PyCQA                                                                       | PyPA                                                              | Astral                                                          |
| リポジトリ   | [PyCQA/bandit](https://github.com/PyCQA/bandit)                             | [pypa/pip-audit](https://github.com/pypa/pip-audit)               | [astral-sh/ruff](https://github.com/astral-sh/ruff)             |
| ドキュメント | [bandit.readthedocs.io/en/latest](https://bandit.readthedocs.io/en/latest/) | [pypi.org/project/pip-audit](https://pypi.org/project/pip-audit/) | [docs.astral.sh/ruff/rules](https://docs.astral.sh/ruff/rules/) |
| ライセンス   | Apache-2.0                                                                  | Apache-2.0                                                        | MIT                                                             |
| 最新リリース | 1.9.4 (2026-02-25)                                                          | v2.10.1 (2026-06-10)                                              | 0.17.8 (2026-12-17)                                             |
| 主用途       | コードの静的解析                                                            | 依存の脆弱性検査                                                  | コードの静的解析                                                |

### Guidelines

**→ [標準] Ruff の `S` ルールを有効にする。[条件付] pip-audit は実行時の外部依存がある場合に追加する。**

- 選定方針: 既存ツールで扱える検査は重複して追加しない
- 採用条件: `S` ルールは規模を問わず有効にする。pip-audit は実行時の外部依存がある場合
- 不採用条件: `S` ルールで足りる場合は Bandit を追加しない。外部依存が無い場合は pip-audit を追加しない
- 併用条件: 言語横断の SAST は [Tool Comparison Matrix](tool-comparison-matrix.md) の判断に従う
- 更新条件: 実行時の依存を追加した時

## Mutation Testing: cosmic-ray vs mutmut

| 比較項目                             | cosmic-ray                                                                                     | mutmut                                                                                         |
| ------------------------------------ | ---------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------- |
| 提供元                               | Sixty North                                                                                    | boxed                                                                                          |
| リポジトリ                           | [sixty-north/cosmic-ray](https://github.com/sixty-north/cosmic-ray)                            | [boxed/mutmut](https://github.com/boxed/mutmut)                                                |
| ドキュメント                         | [cosmic-ray.readthedocs.io/en/latest](https://cosmic-ray.readthedocs.io/en/latest/)            | [mutmut.readthedocs.io/en/latest](https://mutmut.readthedocs.io/en/latest/)                    |
| ライセンス                           | MIT                                                                                            | BSD-3-Clause                                                                                   |
| 最新リリース                         | v8.9.0 (2026-11-10)                                                                            | 3.10.0 (2026-12-02)                                                                            |
| 利用実績 (2026-12-24 確認)           | GitHub star 671、PyPI 月間 約 93 万件 ([pypistats](https://pypistats.org/packages/cosmic-ray)) | GitHub star 1661、PyPI 月間 約 1,094 万件 ([pypistats](https://pypistats.org/packages/mutmut)) |
| 直近 12 か月の保守 (2026-12-24 確認) | リリース 5 回、コミット 40 件 (主な開発者は 1 人)                                              | リリース 7 回、コミット 206 件 (主な開発者は複数)                                              |
| テストの指定                         | 任意のコマンド (`test-command`)                                                                | pytest を利用し、対象パッケージを `source_paths` で指定                                        |
| ソースの変更                         | その場で書き換えて戻す                                                                         | `mutants/` にコピーして実行                                                                    |
| 閾値での失敗                         | ✅ (`cr-rate --fail-over`、生存率)                                                             | ⚠️ (`--exit-code` と統計の出力を使って判定する)                                                |
| テストの選択実行                     | ❌                                                                                             | ✅                                                                                             |

### Guidelines

**→ [任意] パッケージとして import する構成では mutmut、スクリプトをファイルパスで読み込む構成では cosmic-ray を採用する。** 実行手段は用意し、CI に組み込むかは利用側が選ぶ。

- 選定方針: 既存のテストをそのまま使い、閾値で合否を判定できるものを優先する
- 採用条件: テストの有効性を定期的に確認したい場合。規模を問わない。mutmut は保守と利用実績で上回り、テストを選択実行できる。cosmic-ray は任意のテストコマンドで実行できる
- 不採用条件: 結果を確認して生存 mutant に対応する担当がいない場合は、CI に組み込まない。mutmut はモジュール名がファイルの位置と一致しない読み込み方では mutant を照合できないため、その構成では使わない
- 併用条件: pytest と併用する
- 更新条件: 候補のメジャー更新時、mutmut の照合方法が変わった時、cosmic-ray の保守が停止した時

## 判定記録

[判定手順](tool-comparison-evaluation-rules.md) を適用した記録。除外条件に該当した候補は無い (2026-12-24 時点)。依存パッケージ数は Python 3.14 向けに `uv pip compile` で解決した値 (本体を除く)。

| 分野           | 選定                | 決定した順 | 根拠                                                                               |
| -------------- | ------------------- | ---------- | ---------------------------------------------------------------------------------- |
| Lint / Format  | Ruff                | 2          | Lint と Format の両方を扱う                                                        |
| 型チェッカー   | ty                  | 3          | ty 1.5.0 は依存 0。basedpyright 1.40.3 は 1、pyright 1.1.414 は 2、mypy 2.5.0 は 5 |
| テスト         | pytest              | -          | 候補はテストランナー 1 つ                                                          |
| パッケージ管理 | uv                  | 3          | 単体の実行ファイルで、Python ランタイムを前提にしない                              |
| コード検査     | Ruff `S`            | 1          | Lint で選んだ Ruff に内包される                                                    |
| Mutation       | mutmut / cosmic-ray | 2          | 構成で分ける。パッケージ import は mutmut、ファイルパス読み込みは cosmic-ray       |
