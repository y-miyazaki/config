# Tool Comparison Matrix (AI Agent Hooks)

AI Agent Hooks のイベント体系・レスポンス形式・Stop 制御方式を横断比較する。

Agent Hooks の概要比較は [tool-comparison-matrix-ai-agent.md](tool-comparison-matrix-ai-agent.md#agent-hooks) を参照。本ドキュメントはイベント単位の詳細仕様に特化する。

## History

| 日付       | 内容                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               |
| ---------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 2026-12-24 | リポジトリ固有の記載 (設定状況・パッケージ名・ファイルパス) を削除し、条件による一般的な記述へ変更 (推奨内容の変更なし。ツール仕様の再確認はしていない)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| 2026-12-20 | 定期更新 (2026-11-25 以降の変更を公式ドキュメント・changelog で確認)。Claude Code: イベント数を 35 種に更新 (`PreSkillShellCommand` 2.1.332 / 2026-11-24、`Interrupt` 2.1.335 / 2026-12-02 で追加。日付は npm registry の公開日時)、Stop・ツール系 hook の stdin に `model` / `context_window` (2.1.345 / 2026-12-10)、連続ブロック上限 8 回は `CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` で変更可と確認。Cursor: 2026-11-30 に Grok Build へ改称 (公式フォーラム告知)、hooks ドキュメントが docs.grok.com へ移転、イベント 21 種・`type: "prompt"`・`loop_limit`・Claude Code hooks (`.claude/settings.json`) の既定読込を確認。Kiro: hook types (2026-12-17 更新) で `SubagentStop` (CLI V3)・File Create/Save/Delete 等のトリガー、PostToolUse の `decision: "block"` による reason 送信、`action.type` が `command` / `agent` であることを確認し修正。Antigravity: PostToolUse の `overwriteResult` (App v2.38.0+ / CLI v1.5.21+)、Stop stdin の `continuationActive` と `terminationReason` の値、`injectSteps` の `ephemeralMessage` 非推奨を確認し修正。Codex: `mcp_tool` handler、プラグイン hooks (0.175.0 / 2026-12-09)、hook 入力への workspace roots (0.178.0 / 2026-12-15) を追記。VS Code: Local harness (本ドキュメントの VS Code 列) が非推奨・2027-02 削除予定で、Copilot harness は Copilot CLI と同じ形式と確認 (migrate ページ 2026-12-15)。比較候補として Agent Plugins 1.1 portable hooks (2026-12-16) を追記。Agent 判定の優先順位を実スクリプトの判定順に合わせて修正し、`HOOK_SESSION_LIMIT` を追記。未検証: Copilot CLI `agentStop` の 8 回上限 (取得できた公式ページは 2026-10-27 時点の版で subagent の scoped Stop について記載)、Copilot CLI 1.0.115 (2026-11-23) の「Prompt hooks now block」が設定ファイル型 `userPromptSubmitted` のブロックを意味するか、Kiro V3 `Stop` の stdin / stdout、Kiro PostToolUse `decision: "block"` の実動作、Grok Build で `.cursor/hooks.json` と `.claude/settings.json` の同一 hook が二重実行されるか、VS Code Local harness で top-level `decision` JSON が受理されるか |
| 2026-11-25 | Cursor `stop` の stdin に `transcript_path`（null 可）を追記。Copilot CLI / Cursor のトランスクリプト行形式は公式ドキュメントに記載なしと確認（未確認として明記）。`stop` の Agent 判定で Cursor 固有フィールドを Kiro より先に判定するようスクリプトを修正                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |
| 2026-11-18 | 全般最新化: Claude Code のイベント数 (33 種)・`tool_response`、Codex の SessionEnd / ModelRequest / Interrupt・設定パス・exit 2 挙動、Cursor の `timeout` キー・matcher・追加イベント、Copilot CLI の 8 回連続ブロック上限・stdin camelCase・`.claude/settings.json` 読込、Kiro V3 の hooks 設定形式 (`version: "v1"` / PascalCase) を公式ドキュメントで確認し修正                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| 2026-06-27 | Codex (OpenAI) を全セクションに追加                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| 2026-06-14 | hooks.json 設定方法セクション追加。ツール並び順を A-Z 順に統一                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| 2026-06-07 | 初版作成。Event Matrix / res Matrix / Stop Block 仕様を整備                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                        |

## Event Matrix

| イベント                    | Antigravity                                                 | Claude Code                                              | Codex                                                     | Copilot CLI                                                                     | Cursor                                                                                      | Kiro CLI                                                | VS Code                                                                                  |
| --------------------------- | ----------------------------------------------------------- | -------------------------------------------------------- | --------------------------------------------------------- | ------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------- | ------------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| 提供元                      | Google DeepMind                                             | Anthropic                                                | OpenAI                                                    | GitHub (Microsoft)                                                              | SpaceXSI (2026-11-30 に Grok Build へ改称)                                                  | AWS                                                     | Microsoft (GitHub)                                                                       |
| ドキュメント                | [antigravity.google](https://antigravity.google/docs/hooks) | [code.claude.com](https://code.claude.com/docs/en/hooks) | [learn.chatgpt.com](https://learn.chatgpt.com/docs/hooks) | [docs.github.com](https://docs.github.com/en/copilot/reference/hooks-reference) | [docs.grok.com](https://docs.grok.com/build/agents-window/hooks) (旧 cursor.com/docs/hooks) | [kiro.dev](https://kiro.dev/docs/hooks/)                | [code.visualstudio.com](https://code.visualstudio.com/docs/agent-customization/hooks) ※4 |
| Session Start               | ✅ SessionStart                                             | ✅ SessionStart                                          | ✅ SessionStart                                           | ✅ sessionStart                                                                 | ✅ sessionStart                                                                             | ✅ SessionStart                                         | ✅ SessionStart                                                                          |
| User Prompt Submit          | ❌                                                          | ✅ UserPromptSubmit                                      | ✅ UserPromptSubmit                                       | ✅ userPromptSubmitted ※3                                                       | ✅ beforeSubmitPrompt ※3                                                                    | ✅ PromptSubmit (CLI はブロック不可)                    | ✅ UserPromptSubmit                                                                      |
| Pre Tool Use                | ✅ PreToolUse                                               | ✅ PreToolUse                                            | ✅ PreToolUse                                             | ✅ preToolUse                                                                   | ✅ preToolUse / beforeShellExecution ※2                                                     | ✅ PreToolUse                                           | ✅ PreToolUse                                                                            |
| Post Tool Use               | ✅ PostToolUse ※1                                           | ✅ PostToolUse                                           | ✅ PostToolUse                                            | ✅ postToolUse                                                                  | ✅ postToolUse / afterFileEdit ※2                                                           | ✅ PostToolUse                                          | ✅ PostToolUse                                                                           |
| Stop (Turn End)             | ✅ Stop                                                     | ✅ Stop                                                  | ✅ Stop                                                   | ✅ agentStop                                                                    | ✅ stop ※2                                                                                  | ✅ Stop (Agent Stop)                                    | ✅ Stop                                                                                  |
| Post Tool Failure           | ❌ (PostToolUse の `error` で判別)                          | ✅ PostToolUseFailure                                    | ❌ (PostToolUse runs for non-zero exit too)               | ✅ postToolUseFailure                                                           | ✅ postToolUseFailure                                                                       | ❌                                                      | ❌                                                                                       |
| Agent Spawn                 | ❌                                                          | ✅ SubagentStart                                         | ✅ SubagentStart                                          | ✅ subagentStart                                                                | ✅ subagentStart                                                                            | ✅ AgentSpawn (CLI 2.x / V3 エイリアス)                 | ✅ SubagentStart                                                                         |
| Subagent Stop               | ❌                                                          | ✅ SubagentStop                                          | ✅ SubagentStop                                           | ✅ subagentStop                                                                 | ✅ subagentStop                                                                             | ✅ SubagentStop (CLI V3 のみ)                           | ✅ SubagentStop                                                                          |
| Session End                 | ❌                                                          | ✅ SessionEnd                                            | ✅ SessionEnd (メインスレッドのみ)                        | ✅ sessionEnd                                                                   | ✅ sessionEnd                                                                               | ✅ SessionEnd (CLI V3)                                  | ❌                                                                                       |
| Interrupt                   | ❌                                                          | ✅ Interrupt (2.1.335+)                                  | ✅ Interrupt                                              | ❌                                                                              | ❌                                                                                          | ❌                                                      | ❌                                                                                       |
| err Occurred                | ❌                                                          | ❌                                                       | ❌                                                        | ✅ errorOccurred                                                                | ❌                                                                                          | ❌                                                      | ❌                                                                                       |
| Notification                | ❌                                                          | ✅ Notification                                          | ❌                                                        | ✅ notification                                                                 | ❌                                                                                          | ❌                                                      | ❌                                                                                       |
| Permission req              | ❌                                                          | ✅ PermissionRequest                                     | ✅ PermissionRequest                                      | ✅ permissionRequest                                                            | ❌                                                                                          | ✅ PermissionRequest (CLI V3 3.4.0+)                    | ❌                                                                                       |
| Compact (Pre/Post)          | ❌                                                          | ✅ PreCompact/PostCompact                                | ✅ PreCompact/PostCompact                                 | ✅ preCompact                                                                   | ✅ preCompact                                                                               | ✅ PreCompact/PostCompact                               | ✅ PreCompact                                                                            |
| Model Invocation (Pre/Post) | ✅ PreInvocation/PostInvocation                             | ❌                                                       | ✅ PreModelRequest/PostModelRequest                       | ❌                                                                              | ❌                                                                                          | ❌                                                      | ❌                                                                                       |
| File Changed                | ❌                                                          | ✅ FileChanged                                           | ❌                                                        | ❌                                                                              | ❌                                                                                          | ✅ File Create / File Save / File Delete (IDE / CLI V3) | ❌                                                                                       |
| Config Change               | ❌                                                          | ✅ ConfigChange                                          | ❌                                                        | ❌                                                                              | ❌                                                                                          | ❌                                                      | ❌                                                                                       |
| Task Created/Completed      | ❌                                                          | ✅ TaskCreated/Completed                                 | ❌                                                        | ❌                                                                              | ❌                                                                                          | ❌                                                      | ❌                                                                                       |
| Teammate Idle               | ❌                                                          | ✅ TeammateIdle                                          | ❌                                                        | ❌                                                                              | ❌                                                                                          | ❌                                                      | ❌                                                                                       |

### Guidelines

**→ どのイベントが存在するかの比較。各イベントで何ができるかは res Matrix を参照。**

- Claude Code が最もイベント種別が豊富（35 種。公式 hooks リファレンスのイベント一覧、2026-12-20 確認）。`PreSkillShellCommand`（2.1.332 / 2026-11-24）と `Interrupt`（2.1.335 / 2026-12-02）が追加された。handler は `command` / `http` / `mcp_tool` / `prompt` / `agent`（`agent` は experimental）。細かいライフサイクル制御が可能
- Antigravity は PreInvocation / PostInvocation で Model 呼び出し前後へのステップ注入ポイントを持つ（他ツールにない独自イベント）
- Stop / PreToolUse / PostToolUse に相当するライフサイクルは全 6 ツールに存在するが、**hooks.json のイベントキー名はツールごとに異なり、大文字小文字も区別される**（例: Claude `Stop` ≠ Cursor `stop`）。hook **スクリプト**は共有可能だが、hook **定義 JSON** はターゲット別パッケージに分離する（後述）
- VS Code は Claude Code と同じ PascalCase イベント名・`hookSpecificOutput` 形式を採用するが、GitHub Copilot CLI とは別実装。`.github/hooks/*.json` を共有するが stdin/stdout の JSON 構造が異なる
- Cursor は camelCase の汎用イベント（`stop`, `preToolUse`, `postToolUse`）に加え、ツール種別ごとの細分化イベント（`beforeShellExecution` / `afterShellExecution` / `beforeMCPExecution` / `afterMCPExecution` / `beforeReadFile` / `afterFileEdit` / `afterAgentResponse` 等）・`afterAgentThought` と Tab 用イベント（`beforeTabFileRead` / `afterTabFileEdit`）、`workspaceOpen` を持つ（計 21 種。2026-12-09 更新の公式 hooks ドキュメント）。**`Stop` や `PreToolUse` など PascalCase キーは Cursor では一致せず、hook は発火しない**
- ※1: Antigravity の PostToolUse は `{}`（変更なし）または `overwriteResult`（agent が見るツール結果の置換。App v2.38.0+ / CLI v1.5.21+）を返す。追加コンテキストの注入手段はなく、agent へのフィードバックには PreInvocation / PostInvocation の `injectSteps` を使用する
- ※2: Cursor の hooks.json はイベント名のケースが厳密一致。`stop` / `preToolUse` / `postToolUse` が正。`Stop` / `PreToolUse` / `PostToolUse` は無視される（unknown event ではなく、単にマッチしない）
- ※3: プロンプト送信前のシークレット検出（betterleaks）に使う。Claude Code は `UserPromptSubmit` の exit 2 または `{"decision":"block"}`、Cursor は `beforeSubmitPrompt` の `{"continue":false,"user_message":...}` または exit 2 でプロンプトをブロックできる。Copilot の `userPromptSubmitted` は設定ファイル型フックの出力が破棄され（`modifiedPrompt` は SDK フックのみ有効）、ブロック不可のため警告のみ。Copilot CLI 1.0.115（2026-11-23）の changelog に「Prompt hooks now block, rewrite, and add context to messages sent while the agent is working」とあるが、設定ファイル型 `userPromptSubmitted` のブロック可否は公式リファレンスで未確認
- ※4: VS Code 列は Local harness（PascalCase・`hookSpecificOutput`）の仕様。Local harness は非推奨で 2027-02 に削除予定（[Migrate customizations](https://code.visualstudio.com/docs/agent-customization/migrate-customizations)、2026-12-15）。Copilot harness は VS Code / Copilot app / Copilot CLI で共通の形式（`agentStop` 等の camelCase、top-level `additionalContext` / `permissionDecision`）を使うため、Copilot CLI 列の仕様に従う
- Grok Build（旧 Cursor）の Agents Window は Claude Code の hooks（`.claude/settings.local.json` / `.claude/settings.json` / `~/.claude/settings.json`）を third-party hooks として読み込む。設定 "Include Third-Party Plugins, Skills, and Other Configs" は既定オンで、`Stop` → `stop` 等にマップし、`decision: "block"` を `followup_message` 相当として扱う（`Notification` / `PermissionRequest` は非対応、`loop_limit` は設定不可）（[Third Party Hooks](https://docs.grok.com/build/agents-window/reference/third-party-hooks.md)）。全ソースの一致する hook が実行されると記載されており、重複除去の記載はない。`.cursor/hooks.json` と `.claude/settings.json` に同じ hook を定義した場合、Grok Build では同一スクリプトが 2 回実行される可能性がある（未検証）

## hooks.json 設定方法

各ツールで hooks を登録する設定ファイルの形式を示す。イベント名・キー名・構造がツールごとに異なるため、同一パッケージから複数ツール向けに配布する場合はターゲット別に定義ファイルを分離する必要がある。以下の `preToolUse` 例の `lean-ctx-bin … hook rewrite` は **形式サンプル**（lean-ctx 本体の hook 統合）である。

### Copilot CLI

設定ファイル: `.github/hooks/<name>.json`（1 ファイル = 1 hook 定義。複数ファイルを配置可能）

```json
{
  "hooks": {
    "agentStop": [
      {
        "type": "command",
        "bash": ".github/hooks/scripts/actionlint.sh",
        "timeoutSec": 60
      }
    ],
    "preToolUse": [
      {
        "type": "command",
        "bash": "npx -y lean-ctx-bin@3.9.12 hook rewrite",
        "timeoutSec": 15
      }
    ]
  },
  "version": 1
}
```

| 項目              | 値                                                   |
| ----------------- | ---------------------------------------------------- |
| イベント名        | camelCase (`agentStop`, `preToolUse`, `postToolUse`) |
| コマンドキー      | `bash`                                               |
| `type` フィールド | `"command"` (必須)                                   |
| `version`         | `1` (トップレベル、必須)                             |
| タイムアウト      | `timeoutSec` (秒)                                    |

### Cursor

設定ファイル: `.cursor/hooks.json`（単一ファイルに全 hook をマージ）。ほかに `~/.cursor/hooks.json`（ユーザー）、Enterprise（MDM: `/etc/cursor/hooks.json` 等）、Team（dashboard 配信）があり、優先度は Enterprise → Team → Project → User。2026-11-30 の Grok Build への改称後も Agents Window は `.cursor/` を使う。Grok Build の Terminal UI は `.grok/hooks/*.json`（`<project>/.grok/hooks/` / `~/.grok/hooks/`）を使う

```json
{
  "version": 1,
  "hooks": {
    "stop": [
      {
        "command": ".cursor/hooks/scripts/actionlint.sh",
        "timeout": 60
      }
    ],
    "preToolUse": [
      {
        "command": "npx -y lean-ctx-bin@3.9.12 hook rewrite",
        "timeout": 15
      }
    ]
  }
}
```

| 項目                     | 値                                                                                                                                                                                                     |
| ------------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| イベント名               | camelCase (`stop`, `preToolUse`, `postToolUse`, `afterFileEdit`, `beforeShellExecution`)                                                                                                               |
| ケース厳密一致           | **必須**。`Stop` / `PreToolUse` / `PostToolUse` は発火しない（PascalCase は Claude/Codex/VS Code 用）                                                                                                  |
| コマンドキー             | `command` (`bash` はエラー)                                                                                                                                                                            |
| `matcher` / `failClosed` | `matcher` 対応 (例: `beforeShellExecution` の正規表現)。`failClosed: true` で hook 失敗時に fail-closed (既定は fail-open)                                                                             |
| `type` フィールド        | 不要（既定 `command`。`"prompt"` も指定可）                                                                                                                                                            |
| `version`                | `1` (トップレベル、必須。省略するとエラー)                                                                                                                                                             |
| タイムアウト             | `timeout` (秒。公式 hooks ドキュメントのキー名)                                                                                                                                                        |
| `stop` の stdout         | `{"followup_message":"..."}`（非空で次ユーザーメッセージを自動送信。`loop_limit` は `stop` / `subagentStop` に適用、デフォルト 5、`null` で上限なし。Claude Code 形式の third-party hooks は上限なし） |
| その他 hook の block     | exit 2 + stderr（`beforeShellExecution` / `afterFileEdit` 等）                                                                                                                                         |

### Claude Code

設定ファイル: `.claude/settings.json` 内の `hooks` キー、または `.claude/hooks/<name>.json`

```json
{
  "hooks": {
    "Stop": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "./scripts/actionlint.sh",
            "timeout": 60
          }
        ]
      }
    ],
    "PreToolUse": [
      {
        "matcher": "Bash|Write",
        "hooks": [
          {
            "type": "command",
            "command": "npx -y lean-ctx-bin@3.9.12 hook rewrite",
            "timeout": 15
          }
        ]
      }
    ]
  }
}
```

| 項目              | 値                                                                   |
| ----------------- | -------------------------------------------------------------------- |
| イベント名        | PascalCase (`Stop`, `PreToolUse`, `PostToolUse`)                     |
| コマンドキー      | `command`                                                            |
| `type` フィールド | `"command"` (必須)                                                   |
| `version`         | 不要                                                                 |
| タイムアウト      | `timeout` (秒。`timeoutSec` ではない)                                |
| `matcher`         | ツール名正規表現フィルタ (空文字 = 全マッチ)                         |
| ネスト構造        | イベント配列 → `{ matcher, hooks: [...] }` の 2 段ネスト             |
| handler `type`    | `command` / `http` / `mcp_tool` / `prompt` / `agent`（experimental） |

### Codex

設定ファイル: `.codex/hooks.json`（trusted project）/ `~/.codex/hooks.json`（`$CODEX_HOME`）/ `/etc/codex/hooks.json`（system）、または `config.toml` 内の `[[hooks.<Event>]]`。`[features] hooks = false` で無効化（`codex_hooks` は非推奨エイリアス）。Windows の system は `%ProgramData%\OpenAI\Codex\hooks.json`、managed は `requirements.toml`。0.175.0（2026-12-09）から Agent Plugins の `plugin.json` で hooks を宣言でき、既存の hook 承認フローで扱われる

```json
{
  "hooks": {
    "Stop": [
      {
        "matcher": "",
        "hooks": [
          {
            "type": "command",
            "command": "./scripts/actionlint.sh",
            "timeout": 600
          }
        ]
      }
    ],
    "PreToolUse": [
      {
        "matcher": "Bash|Write",
        "hooks": [
          {
            "type": "command",
            "command": "npx -y lean-ctx-bin@3.9.12 hook rewrite",
            "timeout": 15
          }
        ]
      }
    ]
  }
}
```

| 項目              | 値                                                                            |
| ----------------- | ----------------------------------------------------------------------------- |
| イベント名        | PascalCase (`SessionStart`, `PreToolUse`, `PostToolUse`, `Stop`)              |
| コマンドキー      | `command`                                                                     |
| `type` フィールド | `"command"` (必須)                                                            |
| `version`         | 不要                                                                          |
| タイムアウト      | `timeout` (秒、デフォルト 600。`SessionEnd` / `Interrupt` は 1 秒、最大 3 秒) |
| `matcher`         | ✅ (正規表現、Claude Code と同形式)                                           |
| Trust review      | 必須 (hash-based)                                                             |
| handler `type`    | `command` / `mcp_tool`（`prompt` / `agent` は解析されるがスキップ）           |

### Kiro CLI

設定ファイル: `.kiro/hooks/<name>.json`（プロジェクト）/ `~/.kiro/hooks/`（グローバル、CLI V3）。1 ファイルに複数 hook を記述可能で、グローバルとワークスペースの hook は併用される。

```json
{
  "version": "v1",
  "hooks": [
    {
      "name": "actionlint",
      "trigger": "Stop",
      "action": { "type": "command", "command": "./scripts/actionlint.sh" },
      "timeout": 60
    },
    {
      "name": "rewrite",
      "trigger": "PreToolUse",
      "action": { "type": "command", "command": "npx -y lean-ctx-bin@3.9.12 hook rewrite" },
      "timeout": 15
    }
  ]
}
```

トリガーは Prompt Submit / Agent Stop / Subagent Stop（CLI V3）/ Session Start / Session End（CLI V3）/ Pre・Post Compaction / Pre Tool Use / Permission Request / Post Tool Use / File Create・Save・Delete / Pre・Post Task Execution 等（[Hook types](https://kiro.dev/docs/hooks/types/)、2026-12-17 更新）。`Stop` には `confirm` ブロック（`confirmCommand` の `{ "skip": true }` 等）がある。

旧形式（オブジェクト形式・camelCase イベント名 `stop` / `preToolUse` / `agentSpawn`）は互換受理されるが、新規設定は PascalCase を推奨する（[Custom agent configuration reference](https://kiro.dev/docs/custom-agents/configuration-reference/)）。

| 項目              | 値                                                                   |
| ----------------- | -------------------------------------------------------------------- |
| イベント名        | PascalCase (`Stop`, `PreToolUse`, `PostToolUse`。camelCase は旧形式) |
| コマンドキー      | `action.command` (`action.type: "command"`)                          |
| `type` フィールド | `action.type` (`command` / `agent`。agent は `action.prompt` を使用) |
| `version`         | `"v1"` (必須、文字列)                                                |
| タイムアウト      | `timeout` (秒、既定 60、`0` で無効)                                  |

### VS Code

設定ファイル: `.github/hooks/<name>.json`（Copilot CLI と同じディレクトリを共有）。以下は Local harness の形式。Local harness は非推奨で 2027-02 に削除予定。Copilot harness では `Stop` → `agentStop` 等の camelCase に移行し、stdin も camelCase（`sessionId` / `toolName` / `toolArgs`）、出力は top-level（`additionalContext` / `permissionDecision`）に変わる（[Migrate customizations](https://code.visualstudio.com/docs/agent-customization/migrate-customizations)）

```json
{
  "hooks": {
    "Stop": [
      {
        "type": "command",
        "bash": ".github/hooks/scripts/actionlint.sh",
        "timeoutSec": 60
      }
    ],
    "PreToolUse": [
      {
        "type": "command",
        "bash": "npx -y lean-ctx-bin@3.9.12 hook rewrite",
        "timeoutSec": 15
      }
    ]
  },
  "version": 1
}
```

| 項目                  | 値                                                                                                         |
| --------------------- | ---------------------------------------------------------------------------------------------------------- |
| イベント名            | PascalCase (`Stop`, `PreToolUse`, `PostToolUse`)                                                           |
| コマンドキー          | `bash`                                                                                                     |
| `type` フィールド     | `"command"` (必須)                                                                                         |
| `version`             | `1` (トップレベル、必須)                                                                                   |
| タイムアウト          | `timeoutSec` (秒)                                                                                          |
| `.github/hooks/` 共有 | Copilot CLI と同一ディレクトリだがイベント名が異なる。両方のイベントを同一 JSON に記載すると両方で動作する |

### Agent Plugins 1.1 portable hooks（比較候補）

[Agent Plugins 1.1](https://vercel.com/changelog/agent-plugins-1-1-brings-portable-hooks-to-agents)（2026-12-16）で、プラグイン同梱の hooks をクライアント間で共通化する portable `hooks.json` が追加された。対応クライアントとして ChatGPT / Codex、GitHub Copilot、Google Antigravity（App v2.39.0+）、Grok Build（旧 Cursor）、Kiro が挙げられており、Claude Code と VS Code は記載がない。仕様は Amazon / Google DeepMind / Microsoft / OpenAI / SpaceXSI / Vercel のメンテナーによる Technical Steering Committee が管理する。

| 項目         | 値                                                                                                                                                                             |
| ------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| イベント     | `SessionStart` / `UserPromptSubmit` / `PreToolUse` / `PostToolUse` / `Stop` の 5 種                                                                                            |
| トップレベル | `$schema`（`https://agent-plugins.org/schemas/1.1.0/hooks.schema.json` 固定）と `hooks` のみ                                                                                   |
| handler      | `command`（必須）/ `args` / `extensions`。`type` / `timeout` / `matcher` は無い                                                                                                |
| 出力         | `SessionStart` / `PostToolUse`: `additional_context`。`UserPromptSubmit`: `additional_context` または `decision: "deny"` + `reason`。`PreToolUse`: `allow` / `deny` + `reason` |
| Stop         | `{"decision":"continue","reason":"..."}`（Antigravity と同じ `continue`。Claude Code 等の `block` とは異なる）                                                                 |

### Guidelines

**→ hooks.json のフォーマットはツール間で互換性がない。ターゲット別パッケージに定義を分離する（単一パッケージで `Stop` を共通キーとして配布する設計は不可）。**

| 差異ポイント     | Codex         | Copilot CLI   | Cursor        | Claude Code   | Kiro CLI         | VS Code       |
| ---------------- | ------------- | ------------- | ------------- | ------------- | ---------------- | ------------- |
| コマンドキー     | `command`     | `bash`        | `command`     | `command`     | `action.command` | `bash`        |
| Stop イベント名  | `Stop`        | `agentStop`   | `stop`        | `Stop`        | `Stop`           | `Stop`        |
| Pre イベント名   | `PreToolUse`  | `preToolUse`  | `preToolUse`  | `PreToolUse`  | `PreToolUse`     | `PreToolUse`  |
| Post イベント名  | `PostToolUse` | `postToolUse` | `postToolUse` | `PostToolUse` | `PostToolUse`    | `PostToolUse` |
| ケース厳密一致   | ✅ PascalCase | ✅ camelCase  | ✅ camelCase  | ✅ PascalCase | ✅ PascalCase    | ✅ PascalCase |
| `version` 必須   | ❌            | ✅            | ✅            | ❌            | ✅ (`"v1"`)      | ✅            |
| タイムアウトキー | `timeout`     | `timeoutSec`  | `timeout`     | `timeout`     | `timeout`        | `timeoutSec`  |
| matcher 対応     | ✅            | ❌            | ✅            | ✅            | ✅               | ❌            |

- Agent Plugins 1.1 portable hooks は Codex / Copilot / Antigravity / Grok Build / Kiro の共通形式になりうるが、主要ターゲットの Claude Code が未対応で、`timeout` / `matcher` を持たず、Stop の契約（`continue`）も既存の `report_failure` と異なる。現時点ではターゲット別パッケージを選び、Claude Code の対応時に再評価する

### APM パッケージでの hooks 配布設計

[APM Hooks and Commands](https://microsoft.github.io/apm/producer/author-primitives/hooks-and-commands/) では、ソース hook JSON を Claude 形式（`PreToolUse`, `Stop`）または Copilot 形式（`preToolUse`, `agentStop`）で記述し、インストール時に各ターゲットの integrator がイベント名をリネームしてマージする。ただし **Cursor の hooks.json はイベントキーがケース厳密一致**であり、PascalCase の `Stop` / `PreToolUse` / `PostToolUse` をそのまま書くと発火しない（2026-07 実測）。

このため APM で複数ターゲットへ配布する場合は、**hooks をターゲット別サブパッケージに最初から分離する**:

| パッケージ例           | `apm.yml` の `target` | hooks JSON のイベントキー例                      |
| ---------------------- | --------------------- | ------------------------------------------------ |
| `<name>-hooks-claude`  | `claude`              | `Stop`, `PreToolUse`, `PostToolUse` (PascalCase) |
| `<name>-hooks-cursor`  | `cursor`              | `stop`, `preToolUse`, `postToolUse` (camelCase)  |
| `<name>-hooks-copilot` | `copilot`             | `agentStop`, `preToolUse`, `postToolUse`         |

- **やってはいけない**: 1 つの hooks パッケージに `Stop` キーだけで全ターゲット向けに配布し、マージ時のリネームに任せる（Cursor ではヒットしない）
- **正しい**: `*-hooks-claude` / `*-hooks-cursor` / `*-hooks-copilot` のようにターゲット別パッケージを分け、各パッケージの `.apm/hooks/*.json` にそのターゲットのネイティブイベント名を直接記述する。hook **スクリプト**（`scripts/*.sh`）は共通化可能
- コンシューマの `dependencies.apm` で `targets:` を指定し、インストール先 harness を限定する（APM 公式推奨）
- Cursor は `version: 1` がないとエラーになる。APM 0.27+ の install が生成物に `version` を付与する前提とし、独自の postinstall strip には依存しない

## res Matrix (Stop / agentStop)

| 項目                             | Antigravity                                                                          | Claude Code                                        | Codex                                          | Copilot CLI                                 | Cursor                                                         | Kiro CLI                                    | VS Code                                                                                               |
| -------------------------------- | ------------------------------------------------------------------------------------ | -------------------------------------------------- | ---------------------------------------------- | ------------------------------------------- | -------------------------------------------------------------- | ------------------------------------------- | ----------------------------------------------------------------------------------------------------- |
| イベント名                       | `Stop`                                                                               | `Stop`                                             | `Stop`                                         | `agentStop` / `Stop`                        | `stop`                                                         | `stop`                                      | `Stop`                                                                                                |
| Block 方式 (推奨)                | exit 0 + JSON                                                                        | exit 2 (stderr) **または** exit 0 + JSON           | exit 0 + JSON **または** exit 2 + stderr       | exit 0 + JSON                               | exit 0 + JSON (`followup_message`)                             | exit 0 + JSON                               | exit 0 + JSON (hookSpecificOutput)                                                                    |
| Block JSON                       | `{"decision":"continue",`<br>`"reason":"..."}`                                       | `{"decision":"block",`<br>`"reason":"..."}`        | `{"decision":"block",`<br>`"reason":"..."}`    | `{"decision":"block",`<br>`"reason":"..."}` | `{"followup_message":"..."}`                                   | `{"decision":"block",`<br>`"reason":"..."}` | `{"hookSpecificOutput":`<br>`{"hookEventName":"Stop",`<br>`"decision":"block",`<br>`"reason":"..."}}` |
| exit 2 の効果                    | hook 自体の失敗として扱われる（agent フィードバックなし）                            | agent 停止を防止 + stderr が agent へ              | reason が agent に届き修正ループに入る         | ユーザーに警告表示のみ                      | ErrorOutput に記録（修正ループにならない）                     | ユーザーに警告表示のみ                      | agent に err ctx として注入                                                                           |
| exit 0 (JSON 無し) の効果        | agent 通常停止                                                                       | agent 通常停止                                     | agent 通常停止                                 | agent 通常停止                              | 通常完了（follow-up なし）                                     | agent 通常停止                              | agent 通常停止                                                                                        |
| reason の扱い                    | system msg として会話に注入                                                          | agent のコンテキストに追加                         | 新しい continuation prompt として agent に送信 | 新しいプロンプトとして agent に送信         | `followup_message` として次ユーザーメッセージに自動送信        | 新しいユーザーメッセージとして agent に送信 | agent のコンテキストに追加                                                                            |
| **ユーザーへの表示**             | ❌ (表示なし)                                                                        | ❌ (表示なし)                                      | ❌ (表示なし)                                  | ❌ (表示なし)                               | ✅ (Hooks チャンネルに stdout / ErrorOutput)                   | ❌ (表示なし)                               | ❌ (表示なし)                                                                                         |
| **agent コンテキスト注入**       | ✅ reason がコンテキストに入る                                                       | ✅ reason がコンテキストに入る                     | ✅ reason がコンテキストに入る                 | ✅ reason がコンテキストに入る              | ✅ `followup_message` が次ターンに渡る                         | ✅ reason がコンテキストに入る              | ✅ reason がコンテキストに入る                                                                        |
| **agent が修正アクションを実行** | ✅ 次ターンで reason に基づき行動                                                    | ✅ 次ターンで reason に基づき行動                  | ✅ 次ターンで reason に基づき行動              | ✅ 次ターンで reason に基づき行動           | ✅ `followup_message` 非空時に自動 follow-up                   | ✅ 次ターンで reason に基づき行動           | ✅ 次ターンで reason に基づき行動                                                                     |
| 連続ブロック上限                 | 数値上限の記載なし（stdin の `continuationActive` で継続中か判定し無限ループを防ぐ） | 8 回（`CLAUDE_CODE_STOP_HOOK_BLOCK_CAP` で変更可） | 不明 (スクリプト側でセーフガード推奨)          | 8 回 (連続ブロック後に CLI がターン終了)    | `loop_limit` デフォルト 5（Claude Code 形式 hooks は上限なし） | 不明                                        | 不明 (AI credits 消費で自然制限)                                                                      |
| JSON 生成要件                    | 有効な JSON 必須                                                                     | 有効な JSON 必須                                   | 有効な JSON 必須                               | 有効な JSON 必須                            | `followup_message` 用に jq 推奨                                | 有効な JSON 必須 (jq 推奨)                  | 有効な JSON 必須                                                                                      |

### Stop stdin / stdout Format

#### Antigravity

stdin:

```json
{
  "executionNum": 5,
  "terminationReason": "NO_TOOL_CALL",
  "error": null,
  "fullyIdle": true,
  "continuationActive": false,
  "conversationId": "...",
  "rootConversationId": "...",
  "hookEventName": "Stop",
  "workspacePaths": ["/workspace"]
}
```

stdout:

```json
{ "decision": "continue", "reason": "修正すべき内容" }
```

#### Claude Code

stdin:

```json
{
  "hook_event_name": "Stop",
  "session_id": "...",
  "cwd": "/workspace",
  "transcript_path": "...",
  "stop_hook_active": false,
  "last_assistant_message": "...",
  "permission_mode": "...",
  "model": "...",
  "context_window": { "context_window_size": 200000 }
}
```

`model` / `context_window.context_window_size` は 2.1.345（2026-12-10）でツール系・permission・Stop hook の入力に追加された。

stdout — block decision:

```json
{ "decision": "block", "reason": "修正すべき内容" }
```

stdout — additionalContext (非エラーフィードバック):

```json
{
  "hookSpecificOutput": {
    "hookEventName": "Stop",
    "additionalContext": "テスト実行してから完了してください"
  }
}
```

#### Codex

stdin:

```json
{
  "hook_event_name": "Stop",
  "session_id": "...",
  "cwd": "/workspace",
  "stop_hook_active": false,
  "last_assistant_message": "...",
  "turn_id": "...",
  "transcript_path": "...",
  "model": "...",
  "permission_mode": "..."
}
```

stdout — block decision:

```json
{ "decision": "block", "reason": "修正すべき内容" }
```

#### Copilot CLI

stdin:

```json
{
  "sessionId": "...",
  "timestamp": 0,
  "cwd": "/workspace",
  "transcriptPath": "...",
  "stopReason": "end_turn",
  "stop_hook_active": false
}
```

stdout:

```json
{ "decision": "block", "reason": "修正すべき内容" }
```

#### Cursor

stdin:

```json
{
  "hook_event_name": "stop",
  "status": "completed",
  "loop_count": 0,
  "conversation_id": "...",
  "generation_id": "...",
  "cursor_version": "3.11.13",
  "workspace_roots": ["/workspace"],
  "transcript_path": "..."
}
```

stdout — 修正ループ用（推奨）:

```json
{ "followup_message": "修正すべき内容" }
```

`followup_message` が非空のとき、Cursor はそれを次のユーザーメッセージとして自動送信する。`loop_count` は follow-up 回数、`loop_limit`（hook 定義、デフォルト 5）で上限を制御する。

`stop` で exit 2 + stderr を使った場合、Hooks チャンネルの ErrorOutput には出るが stdout は `{}` のままになり、修正ループには入らない（2026-07 実測）。lint/test ゲートには `followup_message` を使う。

`afterFileEdit` / `beforeShellExecution` 等の **非 `stop` hook** では、引き続き exit 2 + stderr でブロック可能。

#### Kiro CLI

stdin:

```json
{
  "hook_event_name": "stop",
  "session_id": "...",
  "cwd": "/workspace",
  "assistant_response": "..."
}
```

stdout:

```json
{ "decision": "block", "reason": "修正すべき内容" }
```

#### VS Code

stdin:

```json
{
  "hook_event_name": "Stop",
  "session_id": "...",
  "cwd": "/workspace",
  "transcript_path": "...",
  "stop_hook_active": false
}
```

stdout:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "Stop",
    "decision": "block",
    "reason": "修正すべき内容"
  }
}
```

### Guidelines

**→ Stop hook は全 6 ツールで agent に修正を強制できる唯一のイベント。lint/test ゲートの第一選択。**

- 全ツールで reason が agent のコンテキストに入り、次ターンで agent が修正アクションを実行する
- Kiro CLI / Copilot CLI は exit 0 + JSON が唯一のブロック手段。exit 2 では警告表示のみで修正ループに入らない
- Claude Code は exit 2 でも stderr が agent に届くため修正ループに入る。JSON 方式も併用可能
- Antigravity は `"continue"` を使う。stdin に `terminationReason`（`NO_TOOL_CALL` / `MAX_INVOCATIONS` / `ERROR` / `USER_CANCELED` 等）があることで検出する。継続中のターンは `continuationActive: true` になる
- Cursor の `transcript_path` は文字列、またはトランスクリプト無効時は `null`（公式 hooks ドキュメント。2026-11-25 確認）。Copilot CLI の `agentStop` は `transcriptPath` を渡す。どちらも公式ドキュメントにトランスクリプトの行形式は記載がなく（未確認）、行形式に依存する判定（レビュー実施済みの検出など）は Claude Code / Codex / VS Code の `transcript_path` 形式でのみ検証済み
- Cursor `stop` は `{"followup_message":"..."}` + exit 0 が修正ループの正規手段。`decision:block` JSON は解釈しない。exit 2 + stderr は ErrorOutput 記録のみで `stop` のゲートには使わない
- Cursor の `afterFileEdit` 等（非 `stop`）は exit 2 + stderr でブロック可能
- JSON は `jq -n --arg` で生成し、改行文字のエスケープを保証する

## res Matrix (PostToolUse)

| 項目                             | Antigravity                                                                         | Claude Code                              | Codex                                        | Copilot CLI                       | Cursor                 | Kiro CLI                                                                                 | VS Code                                          |
| -------------------------------- | ----------------------------------------------------------------------------------- | ---------------------------------------- | -------------------------------------------- | --------------------------------- | ---------------------- | ---------------------------------------------------------------------------------------- | ------------------------------------------------ |
| イベント名                       | `PostToolUse`                                                                       | `PostToolUse`                            | `PostToolUse`                                | `postToolUse`                     | `afterFileEdit`        | `PostToolUse`（V3。旧 `postToolUse`）                                                    | `PostToolUse`                                    |
| exit 0 + stdout の効果           | `{}` で変更なし。`overwriteResult` でツール結果を置換 (App v2.38.0+ / CLI v1.5.21+) | JSON output 処理                         | JSON output 処理                             | STDOUT captured (非表示)          | 不明                   | JSON 1 個。`decision: "block"` で reason を agent へ送信（公式 hook types 記載。実測未） | JSON output 処理                                 |
| exit 2 の効果                    | 不明                                                                                | STDERR を Claude に表示 (ツール実行済み) | feedback が agent に届く                     | STDERR をユーザーに警告           | agent にフィードバック | STDERR をユーザーに警告                                                                  | agent に err ctx として注入                      |
| exit code で block 可能か        | ❌ (ツール実行済み)                                                                 | ❌ (ツール実行済み)                      | ✅ `decision: "block"` で tool result を置換 | ❌ (ツール実行済み)               | ❌                     | ❌                                                                                       | ✅ `decision: "block"` で停止可                  |
| **ユーザーへの表示**             | ❌                                                                                  | ❌ (表示なし)                            | ❌ (表示なし)                                | ⚠️ exit 2 時のみ警告表示          | 不明                   | ⚠️ exit 2 時のみ警告表示                                                                 | ❌ (表示なし)                                    |
| **agent コンテキスト注入**       | ⚠️ `overwriteResult` による結果置換のみ                                             | ✅ additionalContext で注入              | ✅ additionalContext / decision:block で注入 | ✅ additionalContext で注入       | ✅ agent に渡る        | ⚠️ `decision: "block"` の reason（公式記載。実測未）                                     | ✅ `hookSpecificOutput.additionalContext` で注入 |
| **agent が修正アクションを実行** | ⚠️ 置換後の結果を agent が参照。修正の強制は Stop で対応                            | ✅ 次ツール呼出し時に認識して対応        | ✅ 次ツール呼出し時に認識して対応            | ✅ 次ツール呼出し時に認識して対応 | ✅ 次ターンで対応      | ⚠️ reason に基づき対応（公式記載。実測未）                                               | ✅ additionalContext / block で対応              |
| matcher (ツール名フィルタ)       | ✅ (正規表現対応)                                                                   | ✅ (`"Edit\|Write"` 等)                  | ✅ (正規表現対応)                            | ❌ (全ツール)                     | ❌ (ファイル編集のみ)  | ✅ (V3。ツール ID / カテゴリ / `@mcp` / 正規表現)                                        | ❌ (全ツール)                                    |

### PostToolUse stdin / stdout Format

#### Antigravity

stdin:

```json
{
  "toolCall": { "id": "...", "name": "editFile", "args": { "path": "src/main.go" } },
  "stepIdx": 3,
  "result": "...",
  "error": null
}
```

stdout: `{}`（変更なし）または `{"overwriteResult":"..."}`（agent が見るツール結果を置換。空文字で削除）。追加のフィードバックには PreInvocation / PostInvocation の `injectSteps` を使用する（`ephemeralMessage` は非推奨、`systemMessage` を使う）:

```json
{
  "injectSteps": [{ "systemMessage": { "systemMessage": "lint結果: エラー3件。修正してください。" } }]
}
```

#### Claude Code

stdin:

```json
{
  "hook_event_name": "PostToolUse",
  "session_id": "...",
  "cwd": "/workspace",
  "tool_name": "Edit",
  "tool_input": { "file_path": "src/main.go" },
  "tool_response": { "filePath": "src/main.go" }
}
```

stdout — additionalContext:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PostToolUse",
    "additionalContext": "lint結果: エラー3件"
  }
}
```

stdout — updatedToolOutput (結果置換):

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PostToolUse",
    "updatedToolOutput": {
      "stdout": "[redacted]",
      "stderr": "",
      "interrupted": false,
      "isImage": false
    }
  }
}
```

#### Codex

stdin:

```json
{
  "hook_event_name": "PostToolUse",
  "session_id": "...",
  "cwd": "/workspace",
  "tool_name": "Edit",
  "tool_input": { "file_path": "src/main.go" },
  "tool_response": "File edited successfully"
}
```

stdout — block + additionalContext:

```json
{
  "decision": "block",
  "reason": "...",
  "hookSpecificOutput": {
    "hookEventName": "PostToolUse",
    "additionalContext": "lint エラーを修正してください"
  }
}
```

#### Copilot CLI

stdin:

```json
{
  "hook_event_name": "postToolUse",
  "session_id": "...",
  "cwd": "/workspace",
  "toolName": "editFiles",
  "toolResult": "..."
}
```

stdout:

```json
{
  "modifiedResult": {
    "resultType": "success",
    "textResultForLlm": "置換後のツール結果"
  },
  "additionalContext": "agent に伝えたい追加情報"
}
```

#### Kiro CLI

stdin:

```json
{
  "hook_event_name": "postToolUse",
  "session_id": "...",
  "cwd": "/workspace",
  "tool_name": "editFiles",
  "tool_input": { "files": ["src/main.go"] }
}
```

stdout: 公式 [Hook types](https://kiro.dev/docs/hooks/types/)（2026-12-17 更新）では exit 0 + JSON 1 個で `{"decision":"block","reason":"..."}` が reason を agent に送り、`systemMessage` は Hook カードにのみ表示される（ツール実行は取り消されない）。上の stdin 例は旧形式（camelCase）で、V3 の PostToolUse stdin は公式ページに記載がない（未確認）。

#### VS Code

stdin:

```json
{
  "hook_event_name": "PostToolUse",
  "session_id": "...",
  "cwd": "/workspace",
  "tool_name": "editFiles",
  "tool_input": { "files": ["src/main.go"] },
  "tool_use_id": "tool-123",
  "tool_response": "File edited successfully"
}
```

stdout — block + additionalContext:

```json
{
  "decision": "block",
  "reason": "Post-processing validation failed",
  "hookSpecificOutput": {
    "hookEventName": "PostToolUse",
    "additionalContext": "lint エラーを修正してください"
  }
}
```

stdout — additionalContext のみ:

```json
{
  "hookSpecificOutput": {
    "hookEventName": "PostToolUse",
    "additionalContext": "lint結果: エラー3件"
  }
}
```

### Guidelines

**→ PostToolUse は agent にフィードバックを渡せるツールが限定的。修正を強制するなら Stop hook を使う。**

- Claude Code / Copilot CLI / VS Code は `additionalContext` で agent のコンテキストに注入し、agent が認識して対応可能
- Kiro は公式 hook types（2026-12-17 更新）で PostToolUse の `decision: "block"` による reason 送信を記載。未実測のため、修正ループは引き続き Stop で行う
- VS Code は PostToolUse でも `decision: "block"` による停止が可能（他ツールにない独自機能）
- Antigravity は PostToolUse で追加コンテキストを渡せない（`overwriteResult` による結果置換のみ）。PreInvocation / PostInvocation の `injectSteps` で補完する設計
- フォーマッタのように「hook 内で修正して終わり」の処理は PostToolUse で十分（agent の行動不要）
- agent に修正を依頼する場合は Stop hook を使うのが全ツール互換

## Stop Block Decision: 実装パターン

`report_failure` 関数を各 hook スクリプトに埋め込み、reason を渡すだけで全 agent に適切なレスポンスを返す。

### 設計方針

1. **stdin キャプチャ**: スクリプト冒頭で stdin を 1 回だけ読み取る（パイプは 2 回読めない）
2. **Agent 判定**: stdin の JSON 構造と環境変数から Agent を特定する（Agent ファースト戦略）
3. **hook_event 取得**: Agent ごとに異なるフィールド名・ケーシングで取得する
4. **res 構築**: Agent と hook_event の組み合わせに応じた JSON を stdout に出力する（Cursor `stop` は `followup_message`。非 `stop` の Cursor / unknown は exit 2 + stderr）

### 判定フロー

### Agent 判定の優先順位

実装（`report_failure`、2026-12-20 時点）の判定順:

| 優先度 | 判定条件                                                                                                                                                                                                                                                                                          | Agent                           |
| ------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------- |
| 1      | `terminationReason` / `toolCall` フィールドあり                                                                                                                                                                                                                                                   | Antigravity                     |
| 2      | `cursor_version` / `generation_id` / `workspace_roots` のいずれかあり                                                                                                                                                                                                                             | Cursor                          |
| 3      | `hook_event_name` あり: `afterFileEdit` / `beforeShellExecution` / `beforeMCPExecution` / `beforeReadFile` → Cursor、`Stop` / `PostToolUse` / `PreToolUse` → Claude Code、camelCase の `stop` / `postToolUse` / `preToolUse` / `agentSpawn` / `userPromptSubmit` → Kiro CLI、その他 → Claude Code | Cursor / Claude Code / Kiro CLI |
| 4      | `hook_event_name` なし、かつ `GITHUB_COPILOT_API_TOKEN` 環境変数、または `transcriptPath` / `stopReason` / `stop_reason` / `toolResult` / `tool_result` あり                                                                                                                                      | Copilot CLI                     |
| 5      | `hook_event_name` なし、かつ `stop_hook_active` / `tool_use_id` あり (`has()` で判定)                                                                                                                                                                                                             | VS Code                         |
| 6      | 上記に該当せず `GITHUB_COPILOT_API_TOKEN` あり                                                                                                                                                                                                                                                    | Copilot CLI                     |
| 7      | stdin 無し / 判定不可                                                                                                                                                                                                                                                                             | fallback (exit 2 + stderr)      |

- Codex は個別判定せず優先度 3 の PascalCase で Claude Code 扱いになる。Stop / PostToolUse の出力形式は Claude Code と同じため結果は互換
- Kiro CLI V3（PascalCase `Stop`）も優先度 3 で Claude Code 扱いになり、`{"decision":"block"}` を返す（V3 の Stop 出力仕様は未確認）
- `hook_event_name` を持つ VS Code Local harness の stdin は優先度 3 で Claude Code 扱いになり、`hookSpecificOutput` ではなく top-level の `decision` を返す。Local harness がこれを受理するかは未検証（Local harness は 2027-02 削除予定）
- Copilot CLI の stdin が `hook_event_name: "postToolUse"` を含む場合は優先度 3 で Kiro CLI 扱いになり、非 `stop` は exit 2 + stderr になる

### Agent 別レスポンス仕様

| Agent       | Stop イベント時の stdout                                                                                       | PostToolUse 時の stdout                                                                                                                               | fallback        |
| ----------- | -------------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------------------------------------------------------------- | --------------- |
| Antigravity | `{"decision":"continue",`<br>`"reason":"..."}` + exit 0                                                        | N/A (出力 `{}` のみ)                                                                                                                                  | exit 0          |
| Claude Code | `{"decision":"block",`<br>`"reason":"..."}` + exit 0                                                           | `{"hookSpecificOutput":`<br>`{"hookEventName":"PostToolUse",`<br>`"additionalContext":"..."}}` + exit 0                                               | exit 2          |
| Codex       | `{"decision":"block",`<br>`"reason":"..."}` + exit 0                                                           | `{"decision":"block",`<br>`"reason":"...",`<br>`"hookSpecificOutput":`<br>`{"hookEventName":"PostToolUse",`<br>`"additionalContext":"..."}}` + exit 0 | exit 2          |
| Copilot CLI | `{"decision":"block",`<br>`"reason":"..."}` + exit 0                                                           | `{"additionalContext":"..."}` + exit 0                                                                                                                | exit 2          |
| Kiro CLI    | `{"decision":"block",`<br>`"reason":"..."}` + exit 0                                                           | exit 2 + stderr<br>(agent に届かない)                                                                                                                 | exit 2          |
| VS Code     | `{"hookSpecificOutput":`<br>`{"hookEventName":"Stop",`<br>`"decision":"block",`<br>`"reason":"..."}}` + exit 0 | `{"decision":"block",`<br>`"reason":"...",`<br>`"hookSpecificOutput":`<br>`{"hookEventName":"PostToolUse",`<br>`"additionalContext":"..."}}` + exit 0 | exit 2          |
| Cursor      | `{"followup_message":"..."}` + exit 0 (`stop`)                                                                 | exit 2 + stderr (`afterFileEdit` 等)                                                                                                                  | exit 2 + stderr |

### 制約事項

- `jq` は有効な JSON 生成に必須。hook スクリプトの依存コマンドとして扱う
- apm 配布ではライブラリの自動コピーが非対応のため、関数はスクリプト本体に埋め込む
- 仕様の正は本ドキュメントと各 Agent の公式仕様とする
- 無限ループ対策: Claude Code と Copilot CLI は 8 回で自動停止する（Copilot は公式 hooks リファレンス記載）が、Kiro CLI / Antigravity / Codex は上限が不明。このため Stop 系 hook スクリプトは、同一のワーキングツリー状態（`git diff HEAD` + 未追跡ファイル内容のハッシュ）を同一セッション内で `HOOK_BLOCK_LIMIT` 回（既定 2）報告した時点で、ツールを実行せず exit 0 にする。状態は `${TMPDIR:-/tmp}/hook-state-<uid>/<session>__<hook>` にハッシュと回数で保存し、ファイル変更で回数をリセットし、hook が通ると状態を消す。加えて `HOOK_SESSION_LIMIT`（既定 0 = 無制限）でセッション内の報告総数にも上限を設定できる。`stop_hook_active` は参照しない
- セッション識別子のフィールドは Agent ごとに異なる（下表）。取得順は `session_id` → `conversation_id` → `sessionId` → `conversationId`、いずれも無ければ共有キー `nosession` を使う

| Agent       | Stop stdin のセッション識別子                                                                                  |
| ----------- | -------------------------------------------------------------------------------------------------------------- |
| Antigravity | `conversationId`                                                                                               |
| Claude Code | `session_id`                                                                                                   |
| Codex       | `session_id`                                                                                                   |
| Copilot CLI | `agentStop`（camelCase）は公式仕様で `sessionId`、`Stop`（VS Code 互換）は `session_id`。上の例は `session_id` |
| Cursor      | `conversation_id`（`session_id` は `sessionStart` / `sessionEnd` のみ）                                        |
| Kiro CLI    | `session_id`                                                                                                   |
| VS Code     | `session_id`                                                                                                   |

## 必須評価軸 (MUST) 判定

この表のスコアと加重平均は旧方式の記録である。次にこの分野の結論を見直す時に、[Tool Comparison Evaluation Rules](tool-comparison-evaluation-rules.md) の判定手順に置き換える。

| 評価軸          | Antigravity | Claude Code | Codex   | Copilot CLI | Cursor  | Kiro CLI | VS Code |
| --------------- | ----------- | ----------- | ------- | ----------- | ------- | -------- | ------- |
| Problem Fit     | 3           | 3           | 3       | 3           | 2       | 3        | 3       |
| Security        | 3           | 3           | 3       | 3           | 2       | 2        | 3       |
| op Model        | 3           | 3           | 3       | 3           | 2       | 3        | 3       |
| Integration     | 3           | 3           | 3       | 3           | 2       | 2        | 3       |
| Cost/TCO        | 3           | 3           | 3       | 3           | 3       | 3        | 3       |
| Maintainability | 2           | 3           | 3       | 2           | 2       | 2        | 3       |
| **加重平均**    | **2.8**     | **3.0**     | **3.0** | **2.8**     | **2.2** | **2.5**  | **3.0** |

- Claude Code: イベント種別最多（35 種）、decision control 最も柔軟、`additionalContext` 活用可。全評価軸で最高
- VS Code: Local harness は Claude Code 互換の `hookSpecificOutput` 形式を採用（2027-02 削除予定。Copilot harness は Copilot CLI 形式）。PostToolUse でも block 可能な唯一のツール。`.github/hooks/` からの設定読み込みで Claude Code 設定と共存可
- Codex: Claude Code と同形式 (PascalCase、matcher、decision JSON)。イベント 14 種で充実 (`PreModelRequest` / `PostModelRequest` / `Interrupt` / `SessionEnd` を含む。`Stop` の matcher は無視される)。hash-based trust review でセキュリティも高い
- Antigravity: PreInvocation で `injectSteps` により ephemeralMessage 注入可能。Stop で `"continue"` による修正ループ構築可能。PostToolUse は観測専用
- Copilot CLI: Claude Code に次ぐイベント数。JSON block decision 対応で Stop ループ構築可能
- Kiro CLI: Stop hook の JSON block 対応で修正ループ構築可能。V3 で SubagentStop・File 系・Task 系トリガーが加わり、PostToolUse の `decision: "block"` も公式記載あり（実測未のためスコアは据え置き）
- Cursor（Grok Build）: `stop` は `followup_message` で修正ループ構築可能。Claude Code hooks の既定読込で互換性は上がったが、同じ hook を両方の設定に定義すると二重実行の懸念があるためスコアは据え置き。`decision:block` JSON は非対応。`afterFileEdit` 等は exit 2 + stderr。独自イベント名のため他ツールとの hooks JSON 混在に注意

## .apm パッケージでの Hook イベント選定

| 観点                                          | PostToolUse                                                        | Stop                            |
| --------------------------------------------- | ------------------------------------------------------------------ | ------------------------------- |
| agent が修正アクションを実行するか            | Claude Code / Codex / Copilot CLI / VS Code（Kiro は公式記載のみ） | ✅ 全ツール                     |
| Kiro CLI で agent にフィードバックが届くか    | ⚠️ (公式は `decision: "block"` を記載。未実測)                     | ✅                              |
| Antigravity で agent にフィードバックが届くか | ⚠️ (`overwriteResult` による結果置換のみ)                          | ✅                              |
| 全ツール互換でスクリプト 1 本で動くか         | ❌ (ツール間で出力形式が異なる)                                    | ✅ (decision + reason で統一可) |
| 実行タイミング                                | ツール実行直後（即時）                                             | ターン完了時（まとめて）        |
| 適したユースケース                            | 自動フォーマット（agent 行動不要）                                 | lint/test エラーの修正ループ    |

**→ .apm パッケージでは Stop 相当イベントの hook を採用する（定義 JSON はターゲット別）。**

- lint/test のエラーを検知して agent に修正させるユースケースでは、Stop 相当イベントが唯一の全ツール互換手段
- PostToolUse は Antigravity では結果置換のみ、Kiro CLI は公式記載のみで未実測のため、修正ループには使わない
- hook スクリプトは 1 本で全 agent 対応可能だが、`.apm/hooks/*.json` のイベントキーはターゲット別パッケージでネイティブ名を使う（Cursor では `stop` / `preToolUse` / `postToolUse`。`Stop` / `PreToolUse` / `PostToolUse` は不可）
- `report_failure` 関数で stdin の `hook_event_name` / `terminationReason` / `cursor_version` 等を判別し、全 agent に適切な JSON または exit code を返す設計とする（Cursor `stop` → `followup_message`、その他 Cursor → exit 2 + stderr）

## 補足

- VS Code の hooks 仕様は [code.visualstudio.com/docs/agent-customization/hooks](https://code.visualstudio.com/docs/agent-customization/hooks) に基づく。GitHub Copilot CLI とは別実装であり、同じ `.github/hooks/` ディレクトリを使用するが stdin/stdout の JSON 構造が異なる点に注意
- Cursor は 2026-11-30 に Grok Build へ改称した（[公式フォーラム告知](https://forum.cursor.com/raw/179623)。デスクトップアプリは Grok Build、旧 Grok Build TUI が端末向け製品になり `/import-claude` で Claude Code 設定を取り込める）。cursor.com/docs/hooks は docs.grok.com へリダイレクトされる。Cursor の hooks 仕様は [docs.grok.com — Hooks](https://docs.grok.com/build/agents-window/hooks)（2026-12-09 更新）に基づく。イベントキーは camelCase 厳密一致（`stop`, `preToolUse`, `postToolUse`）。`stop` の修正ループは `followup_message` が正規 API（exit 2 + stderr は Hooks ログ用でゲートには非推奨）
- APM hooks 配布の設計指針は [microsoft.github.io/apm — Hooks and Commands](https://microsoft.github.io/apm/producer/author-primitives/hooks-and-commands/) を参照。複数ターゲットへ配布する場合はターゲット別 hooks パッケージに分離する
- Antigravity の hooks 仕様は [antigravity.google/docs/hooks](https://antigravity.google/docs/hooks) の正式仕様に基づく。旧 Gemini CLI ([geminicli.com](https://geminicli.com/docs/hooks/reference/)) とはイベント名・JSON 形式が異なるため注意
- Antigravity の PostToolUse は `{}` または `overwriteResult`（結果置換）のみ。agent へのフィードバックには PreInvocation / PostInvocation の `injectSteps` または Stop の `{"decision":"continue","reason":"..."}` を使用する。hooks 設定は `.agents/hooks.json`（ワークスペース）/ `~/.gemini/config/hooks.json`（ユーザー）/ プラグインの `hooks.json` で、`~/.gemini/antigravity-cli/settings.json` 内の hooks は読み込まれない。App v2.39.0+ は Agent Plugins 1.1 の portable `hooks.json` に対応
- Copilot CLI は camelCase に加え PascalCase（VS Code 互換、snake_case フィールド）のイベント名も受理し、`.github/copilot/settings.json` / `.claude/settings.json` 等のインライン `hooks` も読み込む（[Hooks reference](https://docs.github.com/en/copilot/reference/hooks-reference)）。`timeoutSec` の既定は 30 秒、`userPromptTransformed` イベントも追加されている。handler は `command` / `http` / `prompt`（`prompt` は `sessionStart` のみ）。1.0.128（2026-12-16）で Agent Plugins 1.1（portable hooks）に対応した
- Kiro CLI V3 は PascalCase イベント名（`Stop` 等）を使うため、「Agent 判定の優先順位」の camelCase による Kiro CLI 判定（優先度 5）は V3 では当てはまらない。V3 の stdin は `hook_event_name` / `cwd` / `session_id` を持つが、Stop の stdin / stdout 仕様は公式ドキュメントで未確認（本ドキュメントの Kiro CLI の Stop 記述は旧仕様ベース）
- Codex の hook 入力には 0.178.0（2026-12-15）から opt-in で workspace roots を含められる。Codex の `PostToolUse` は exit 2 で feedback がツール結果を置き換える。`Stop` / `SubagentStop` は exit 2 + stderr でも継続する（[Hooks](https://learn.chatgpt.com/docs/hooks)）
- 各ツールの hooks 仕様 URL は変更される可能性があるため、定期的に確認する
