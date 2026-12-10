# Personal Agent Skills

個人利用する [Agent Skills](https://agentskills.io/) のコレクションです。各 skill は [Agent Skills specification](https://agentskills.io/specification) に従います。

## Installation

Claude Code では plugin として、Codex など他のエージェントでは `gh skill` で導入します。同じ skill を両方の経路で導入すると重複して表示されるため、エージェントごとにどちらか一方を使います。

### Claude Code plugin

このリポジトリは Claude Code の plugin marketplace（`yami-beta`）を兼ねており、skill を用途別の plugin として配布します。必要な plugin だけを導入します。

| Plugin | Skill |
| --- | --- |
| `yami-beta-skills` | `commit`, `pr-create`, `pr-resume`, `pr-merge`, `pr-monitor`, `cloud-handoff`, `manage-task-sessions` |
| `software-factory` | `setup-workflow`, `plan-requirement`, `pick-task`, `implement-task`, `create-follow-up`, `sync-issues` |

`software-factory` は `commit` と `pr-create` を使うため `yami-beta-skills` に依存しており、導入すると `yami-beta-skills` も導入されます。リポジトリ固有の運用に依存するため、`--scope project` で対象リポジトリに導入します。

```sh
claude plugin marketplace add yami-beta/skills
claude plugin install yami-beta-skills@yami-beta

# Software factory を project scope へ（対象リポジトリ内で実行）
claude plugin install software-factory@yami-beta --scope project
```

plugin の skill は `/yami-beta-skills:commit` のように plugin 名で修飾して呼び出します。この README の `$pr-resume` のような例は、plugin では `/yami-beta-skills:pr-resume` に読み替えます。

plugin に `version` を持たせていないため、commit SHA で更新を判定します。自作 marketplace は auto-update が既定で無効なので、`claude plugin marketplace update yami-beta` の後に `claude plugin update <plugin>@yami-beta` で更新するか、`/plugin` の Marketplaces タブで auto-update を有効にします。

#### Cloud sessions

クラウドセッションは手元に登録した marketplace や導入した plugin を読み込まず、リポジトリの `.claude/settings.json` で宣言した marketplace も追加しません。claude.ai/code の環境設定にある setup script で、GitHub からこの marketplace を登録し、その環境で使う plugin を導入します。

```sh
#!/bin/bash
claude plugin marketplace add yami-beta/skills || true
claude plugin install yami-beta-skills@yami-beta || true
```

setup script は Claude Code の起動前に実行されます。セッションに yami-beta/skills を追加する必要はなく、`claude --cloud` で作業対象のリポジトリだけを clone するセッションでも plugin を使えます。

setup script の結果は環境単位でキャッシュされ、その環境のすべてのセッションで使われます。導入した plugin もキャッシュした時点の内容になるため、skill の更新が反映されない場合は環境のキャッシュを作り直します。

使う plugin はプロジェクトごとに環境を分けて選びます。1つの環境で複数のプロジェクトを使い分けたい場合は、setup script では marketplace の登録だけを行い、作業対象のリポジトリの `.claude/settings.json` で使う plugin を有効にしてコミットします。

```json
{
  "enabledPlugins": {
    "yami-beta-skills@yami-beta": true
  }
}
```

marketplace 内の plugin は、導入しなくても `enabledPlugins` で有効になります。他の人と共有するリポジトリにコミットすると、marketplace を登録していない人の環境では plugin が見つからないエラーが表示されます。

### apm (cloud sessions)

クラウドセッションに plugin ではなく修飾なしの skill として導入したい場合は、[apm](https://github.com/microsoft/apm) で user scope（`~/.claude/skills`）へ導入します。手順は `scripts/install-skills.sh` にまとめてあり、環境の setup script からは導入する skill 名を渡して実行するだけです。

```sh
#!/bin/bash
curl -fsSL --retry 3 https://raw.githubusercontent.com/yami-beta/skills/main/scripts/install-skills.sh \
  | bash -s -- manage-task-sessions pr-create pr-merge pr-resume \
  || echo "skill の導入に失敗しました（skill なしで起動します）" >&2
```

setup script が失敗するとセッションが起動しないため、末尾の `||` で導入の失敗を無視します。作業対象のリポジトリの `.claude/skills` と同名の skill は重複して表示されるため、引数に含めません。`~/.apm/apm.yml` は指定した skill だけの内容で上書きされます。

取得する ref は `SKILLS_REF`（既定は `main`）、apm のバージョンは `APM_VERSION` で変えられます（`| SKILLS_REF=my-branch bash -s -- ...`）。クラウドセッションの proxy は api.github.com への問い合わせを 403 にするため、スクリプトは apm のバージョンを固定し、`apm install -g owner/repo` の代わりに `apm.yml` を書いてから `apm install -g` を実行します。

### gh skill

[GitHub CLI](https://cli.github.com/) の `gh skill`（preview）で導入します。skill によって適した scope が異なります。

- **project scope**（`--scope` の既定値）: GitHub の Issue statuses や label を前提とする Software factory の skill（`setup-workflow`, `plan-requirement`, `pick-task`, `implement-task`, `create-follow-up`, `sync-issues`）。リポジトリ固有の運用に依存するため、対象リポジトリの中で導入します。
- **user scope**: リポジトリ固有の前提を持たない `commit`, `pr-create`, `pr-resume`, `pr-merge`, `pr-monitor`, `cloud-handoff`, `manage-task-sessions`。

```sh
# Software factory の skill を project scope へ（対象リポジトリ内で実行）
for s in setup-workflow plan-requirement pick-task implement-task create-follow-up sync-issues; do
  gh skill install yami-beta/skills "$s" --agent claude-code
done

# 汎用 skill を user scope へ
for s in commit pr-create pr-resume pr-merge pr-monitor cloud-handoff manage-task-sessions; do
  gh skill install yami-beta/skills "$s" --agent claude-code --scope user
done
```

`gh skill install` が一度に受け付ける skill は1つのため、skill ごとに実行します。

`--agent` には利用するエージェントの識別子を指定します。Codex は `codex`、Cursor は `cursor`、Gemini CLI は `gemini-cli` に置き換えます。利用可能な値は `gh skill install --help` で確認できます。

同名の skill が両 scope に存在する場合、Claude Code は user scope を優先します。project scope の版を使わせたい skill は user scope へ導入しないでください。

#### Updating

更新は `gh skill update --all` で行います。リリースタグは作成していないため、既定ブランチの HEAD が常に取得されます。scope ごとに導入した skill は、その scope の位置（project scope なら対象リポジトリ内）で更新します。

エージェントごとのディレクトリへ配置されるのは複製であり、`gh skill update` で上書きされます。skill を変更するときはこのリポジトリを編集してください。frontmatter の `metadata.github-*` は install 時に注入されるものであり、このリポジトリ側の `SKILL.md` には持たせません。

`gh skill update` は skill の改名・削除を追随しません。旧パスを指す installed copy を残したまま "All skills are up to date." と報告します。改名・削除したときは `--force` 付きの install で導入し直し、旧ディレクトリを手動で削除してください（`gh skill` に uninstall subcommand はありません）。

このリポジトリ自身の中で `gh skill update --all` や `gh skill list` を実行すると、`skills/*` が project scope の published skill として列挙され、`<name> has no GitHub metadata` という warning が出ます。正本に `metadata.github-*` を持たせない運用どおりの状態であり、installed copy の更新漏れとは別です。

## Repository structure

```text
.claude/
└── skills/<skill-name>   # このリポジトリ自身で使う skill の symlink
.claude-plugin/
└── marketplace.json      # Claude Code plugin marketplace と各 plugin の skill 構成
scripts/
└── install-skills.sh     # クラウドセッションの setup script から skill を apm で導入する
skills/
└── <skill-name>/
    ├── SKILL.md          # 必須: YAML frontmatter と指示
    ├── scripts/          # 任意: 実行可能な処理
    ├── references/       # 任意: 必要時に読む資料
    ├── assets/           # 任意: テンプレートなどの静的リソース
    └── agents/           # 任意: Codex/OpenAI 向け UI metadata
```

このリポジトリ自身での作業では、project scope での導入が適した Software factory の skill（`setup-workflow`, `plan-requirement`, `pick-task`, `implement-task`, `create-follow-up`, `sync-issues`）と、作業セッションの管理に使う `manage-task-sessions` を、`.claude/skills/` の symlink から `skills/` の正本のまま読み込みます。checkout した branch の skill が使われるため、クラウドセッションでも setup script や plugin の導入は不要で、skill を編集する作業セッションも変更中の内容で動作します。呼び出し名は `/implement-task` のように修飾なしになります。`commit` や `pr-create` などの他の汎用 skill は対象外のため、user scope で導入します。symlink 対象の skill を plugin や `gh skill` でも導入していると重複して表示されるため、このリポジトリでは `software-factory` を導入しないでください。`yami-beta-skills` を plugin で導入している場合は `manage-task-sessions` が重複して表示され、修飾なしの `/manage-task-sessions` が checkout した branch の内容です。

`SKILL.md` の `name` は親ディレクトリ名と一致させ、64文字以内の lowercase kebab-case にします。`description` には skill の機能と発火条件の両方を記載します。`agents/` は Agent Skills specification が許容する追加ディレクトリであり、skill の移植性に必要な情報は `SKILL.md` と標準リソース内に保持します。

`allowed-tools` は Agent Skills specification に従う space-separated string とし、権限付与が実装されていないエージェントでも skill 本体が動作するよう、処理の前提にはしません。`argument-hint` は Claude Code と GitHub Copilot の入力 UI 向け拡張として文字列で記述し、Codex ではこの補助情報の動作を前提にしません。仕様外キーを拒否する厳格な配布経路には、そのままでは使用できない点に注意してください。

skill は単体で完結させ、利用者側の `CLAUDE.md` や `AGENTS.md` など外部の設定に依存する記述を置きません。skill の動作に必要な前提は `SKILL.md` と標準リソースの中に書きます。

## Git/GitHub workflow

日々の commit と Pull Request 操作を担う skill です。`pr-create` は未コミットの変更があれば `commit` を呼び、PR 作成後に `pr-monitor` で CI を監視します。`pr-merge` も CI が pending のとき `pr-monitor` を呼びます。

| Skill | 役割 |
| --- | --- |
| [`commit`](skills/commit/SKILL.md) | 変更を確認し、Conventional Commits 形式の commit を作成する |
| [`pr-create`](skills/pr-create/SKILL.md) | 未コミットの変更を commit し、push して Pull Request を作成する |
| [`pr-resume`](skills/pr-resume/SKILL.md) | 自動実装などが作成した既存 PR を引き継ぎ、残作業の実装・修正・検証を現在のセッションで行う |
| [`pr-merge`](skills/pr-merge/SKILL.md) | CI とレビュー状態を確認し、リポジトリの慣習に応じた方法で merge する |
| [`pr-monitor`](skills/pr-monitor/SKILL.md) | CI チェックの完了を監視し、結果を報告する |

## Session handoff

[`cloud-handoff`](skills/cloud-handoff/SKILL.md) は、ローカルで進めている作業のコード・判断・残作業・検証結果を、Claude Code や Codex のクラウドセッションへ引き継ぎます。利用可能な正式機能で受け渡し、直接起動できない環境では引き継ぎ文と手動操作を返します。

利用例: `$cloud-handoff この作業をクラウドに引き継いで、残りの実装とテスト、PR 作成まで進めてください`。実行せず準備だけ行う場合は、その旨を指定します。

既存 PR の作業をクラウドで進める場合は、PR の head branch を checkout してから `claude --cloud` でクラウドセッションを開始します。クラウドセッションは現在の branch の GitHub 上の状態から開始します。クラウドセッション内で `pr-resume` を使うと、環境が既定の作業 branch を指示していても PR の head branch で作業し、そこへ push します。

```sh
gh pr checkout 123
claude --cloud "PR #123 を引き継いで、レビュー指摘を修正して PR を更新してください"
```

`claude --cloud` は CLI の既定のクラウド環境を使います。リポジトリごとに環境を固定する場合は、作業対象のリポジトリの `.claude/settings.json` に環境 ID を設定します。user settings の値（`/remote-env` で選んだ環境）より優先されます。環境 ID は、`/remote-env` で環境を選んだ後に `~/.claude/settings.json` の同じキーから確認できます。

```json
{
  "remote": {
    "defaultEnvironmentId": "env_..."
  }
}
```

## Session management

[`manage-task-sessions`](skills/manage-task-sessions/SKILL.md) は、1つの会話を管理セッションにして、Issue の実装や既存 PR の引き継ぎをクラウドの作業セッションに依頼し、追加指示を同じ作業セッションへ送ります。Issue の運用や label を前提にしないため、どのリポジトリでも使えます。管理する範囲は、sub-issue を持つ親 Issue があればその親 Issue、なければ会話で示した Issue・PR・依頼の集まりです。

管理セッションにする会話で `$manage-task-sessions #123 の実装をクラウドに依頼して` と頼みます。既存 PR も `$manage-task-sessions PR #456 のレビュー指摘への対応をクラウドに依頼して` と引き継げます。その後は同じ会話で「#456 の互換性も確認して」と頼むと、担当の作業セッションに追加指示が届きます。Claude Code では管理ボードを非公開の Artifact として作り、各作業項目の Issue・PR・担当の作業セッションを開くリンクを並べるので、作業セッションを開いて直接指示することもできます。

Codex デスクトップで「#123 の実装用に Codex Cloud の作業チャットを作って」と指定すると、対象のクラウド環境で作業チャットを作り、追加指示も同じチャットに送ります。作業チャットの環境には対象 repository を用意します。

実行先を省略すると、Claude Code のクラウドセッションを使います。新規実装の進め方は、作業セッションが対象 repository の規約と、その環境で使えるスキルから選びます。既存 PR の引き継ぎには `pr-resume` を使うため、上記の [Cloud sessions](#cloud-sessions) の設定で、作業セッションの環境に `yami-beta-skills@yami-beta` を導入しておきます。[Software factory](#software-factory) を導入した repository では、作業セッションの環境で `software-factory@yami-beta` も有効にすると、Issue の実装に `implement-task` が使われ、status・label と依存関係の着手条件が守られます。

たとえば、通知一覧に未読フィルターを追加する場合は、次のように進めます（番号は架空です）。

1. 管理セッションにする会話で「`$manage-task-sessions #234 の実装をクラウドに依頼して`」と頼みます。
2. 作業セッションが Issue `#234` の実装を終え、管理セッションの会話に PR `#567` のリンクが返ります。
3. 返されたリンクから GitHub で PR `#567` を開き、**Files changed** で未読だけに絞り込めるかをレビューします。修正が必要なら、同じ管理セッションの会話で「`PR #567` で、未読が0件のときに空の一覧が表示されるよう作業セッションに修正を依頼して」と頼みます。
4. 同じ作業セッションが PR `#567` のブランチに修正を追加コミットして push します。利用者はその PR の **Commits** から追加コミットの差分を開き、未読が0件のときに空の一覧が表示されるようになったかを再レビューします。

## Software factory

既存の要件 Issue、または実装中に agent が提案した follow-up Issue を起点に、以下のスキルを順に組み合わせると、要件の整理から実装 Pull Request までを GitHub Issue の依存関係付きで進行できます。

要件 Issue は自由形式で、初期段階では背景や要望だけの記述でも構いません。Agent は元の記述を保持し、コメントや codebase の調査結果を使って、利用者視点の課題と解決、実装に必要な合意と判断、task への分割を親 Issue に追記します。受入条件と検証方法は分割後の task Issue が持ちます。

分割した task の実装をクラウドの作業セッションに任せ、進捗をまとめて追うには、親 Issue を設計した会話で [`manage-task-sessions`](#session-management) を使います。

| Skill | 役割 |
| --- | --- |
| [`setup-workflow`](skills/setup-workflow/SKILL.md) | workflow が使う Issue statuses を確認し、固定 label を repository に作成・検証する |
| [`plan-requirement`](skills/plan-requirement/SKILL.md) | 要件を整理して調査・設計・実装計画を親 Issue に追記し、承認後に依存関係付きの task sub-issue へ分割する |
| [`pick-task`](skills/pick-task/SKILL.md) | 定期実行向けに、着手可能な task を1件選択して確保する |
| [`implement-task`](skills/implement-task/SKILL.md) | 指定された task を実装して Pull Request を作る |
| [`create-follow-up`](skills/create-follow-up/SKILL.md) | task 範囲外で見つけた改善を重複のない backlog Issue として提案する |
| [`sync-issues`](skills/sync-issues/SKILL.md) | native metadata から Issue status と `needs-input` を整合し、後続 task の解放と要件 Issue の完了を判定する |

### Skill design

開発 workflow の skill はモデルを問わず使えるよう、成果物・完了条件・判断の境界を定義します。調査や実装の順序、質問の数・書式は task に応じてエージェントが選びます。対象は Issue 駆動の setup・選択・設計・実装・follow-up・状態整合を担う6スキルです。

設計には別セッションへ引き継ぐべき挙動・制約・判断を残し、task の受入条件には新たな成果と維持すべき性質を含められます。検証は変更に応じて選び、repository の必須チェックを守ります。GitHub の依存確認、排他、重複防止、automation の opt-in は引き続き必要です。

### Workflow metadata contract

GitHub native metadata を事実の正本とし、作業段階は GitHub の Issue statuses（パブリックプレビュー）、段階とは別の情報は固定 label で表す。同じ情報を status と label の両方で持たない。workflow を導入する repository では、最初に `setup-workflow` で Issue statuses が使えることを確認し、必要 label を準備する。Issue statuses が使えない repository では workflow を使えない。

| Status | 意味 |
| --- | --- |
| Backlog | 未整理または planning 開始前 |
| Todo | 次の workflow を開始できる |
| In progress | planning、task 分割、実装のいずれかを実行中 |
| In review | task を閉じる Pull Request 作成済みで、CI または人間の review 待ち |

| Label | 意味 |
| --- | --- |
| `kind:requirement` | 人間または agent が作成した要件、または複数 task をまとめる親 Issue |
| `kind:task` | 原則1つの Pull Request で完了する実装 sub-issue |
| `needs-input` | In progress の requirement が、人間による判断・入力を待っている |
| `automation:enabled` | scheduled agent がこの Issue を処理してよいという opt-in gate |
| `origin:agent` | agent が発見し、人間の triage 待ちとして作成した follow-up Issue |

open な workflow 管理対象 Issue は `kind:*` を1つだけ持ち、status は必ず1つになる。`needs-input` は open で In progress の requirement にだけ付ける。`automation:enabled` は作業段階とは独立して付け外しする。priority label は作らず、repository の規約、milestone due date、Issue 番号から dispatch 時に決める。

skill は実行ごとに `GET /repos/{owner}/{repo}/planning-statuses` を取得し、名前から特定した status の `id` で Issue の `status.id` を比べる。status の書き込みは REST の `status` に名前を渡し、open 状態の status だけを書く。GitHub の自動遷移（assign や PR のリンクによるもの）には頼らず、人間の画面操作で status が変わっても `sync-issues` が事実から再計算する。検証時点では、open 中の status 変更は Issue のタイムラインにも events API にも記録されなかった。

状態の事実が矛盾する場合は、次の優先順位で扱う。

1. Issue の open / closed を完了状態の正本にする。close すると GitHub が status を Done / Not planned / Duplicate に連動させる。closed Issue の status と label は判定に使わない。
2. requirement と task の階層は native sub-issue、task の prerequisite は native issue dependency を正本にする。依存待ちを表す status や label は持たない。
3. assignee、task を閉じる open Pull Request を実行中状態の根拠にする。
4. status と `needs-input` は上記の事実を検索・表示しやすくした materialized state とし、reconciliation で欠落・矛盾を修復する。

基本遷移は次のとおり。`+ needs-input` は status ではなく label の付与を表す。

```text
requirement: Backlog -> In progress (+ needs-input) | Todo -> In progress -> closed
task:        Todo -> In progress -> In review -> closed
```

旧運用の `workflow:*` label（`workflow:backlog`、`workflow:ready`、`workflow:blocked`、`workflow:in-progress`、`workflow:review`）は使わない。`setup-workflow` は `workflow:needs-input` を `needs-input` に改名し、ほかの旧 label は作成も削除もしない。旧 `workflow:*` が付いた open Issue は status 方式への移行前とみなし、どの skill も着手や更新の対象にせず、移行が必要なことを報告する。移行では次の対応で status を設定してから旧 label を外し、その後 `sync-issues` の reconciliation を実行する。

| 旧 label | 移行後 |
| --- | --- |
| `workflow:backlog` | Backlog |
| `workflow:ready` | Todo |
| `workflow:blocked` | Todo（依存は native dependency のまま） |
| `workflow:in-progress` | In progress |
| `workflow:review` | In review |
| `workflow:needs-input` | In progress ＋ `needs-input` |

担当者と status は GitHub の画面で作業状況を確認するために使います。同時実行は呼び出し元で防ぎ、同じ repository の定期実行・イベント・手動実行を直列にします。自動実行は共通の排他枠を使い、これを保証できない環境では手動で1件ずつ実行します。同じ GitHub アカウントを使う別 session も同時に動かしません。`sync-issues` → `pick-task` → `implement-task` は1回の連続した実行として扱い、途中で別の実行を割り込ませません。

担当設定に失敗したら実装を始めません。中断時は担当を保持し、担当者が再開するか、変更内容を確認して明示的に担当を解除します。同じアカウントが担当しているという理由だけで、別 session の作業を引き継ぎません。

### Pull Request 作成後

`implement-task` は task を閉じる PR を作り、変更概要・検証結果を PR 本文に記録して終了します。status の In review は PR 作成済みの表示です。担当者は PR 対応中も保持します。

レビュー、CI 失敗への修正、マージは人間が確認し、必要に応じてエージェントへ依頼します。既存 PR の実装作業を引き継ぐ場合は `pr-resume` を使います。例えば `$pr-resume <PR URL> レビュー指摘と CI 失敗を修正して PR を更新してください` と依頼します。Claude Code デスクトップアプリなど対応する環境では、引き継いだ PR の自動修正（Auto-fix）を現在のセッションで有効にします。マージで task が閉じた後、`sync-issues` が後続 task の着手可否を更新します。親要件は設計の「分割」と全 sub-issue の対応を確認し、作成漏れがなく全件 completed の場合だけ閉じます。

設計は通常の `## 設計` 見出しで記録します。子タスク一覧と依存関係は GitHub の sub-issue・dependency に任せ、本文へ別の索引を作りません。follow-up の重複は問題箇所、期待する成果、関連 Issue/PR から確認します。

### Agent-created follow-up work

実装または review 中に現在の task 範囲外の改善を見つけた場合、現在の変更へ混ぜず、Pull Request の作成と確認後に `create-follow-up` で standalone requirement を提案します。作業中は候補と根拠を保持し、最後に関連する候補をまとめて重複を検索するため、発見のたびに Issue を作成しません。

作成する Issue は `kind:requirement`、`origin:agent` と status Backlog を持ち、source Issue/PR、確認できた根拠、期待成果、現在の task との境界、受入条件を記録します。native parent、dependency、assignee、`automation:enabled` は設定しません。人間が triage し、採用する場合に `plan-requirement` から通常の planning workflow を開始します。

follow-up の作成失敗や重複は、完成した source Pull Request を取り消す理由にしません。security finding や秘密情報は公開 Issue にせず、人間へ安全な報告経路が必要なことを返します。定期的な codebase 探索による Issue 生成はこの workflow に含めず、初期運用では実装・review 中に得た具体的な発見だけを対象にします。

### Trigger patterns

特定の open Issue の status や label を修復する場合は、`sync-issues` にその Issue を指定します。親や依存先は判定に必要な範囲で参照し、更新対象は指定した1件に限ります。

定期実行では `sync-issues` → `pick-task` → `implement-task` の順に実行し、最大1件の task を扱います。候補は `kind:task`、`automation:enabled` を持ち、status が Todo の open Issue に限定します。

イベント駆動では、承認済みの task 分割後に依存のない task を `implement-task` に渡します。task が閉じたら `sync-issues` の event mode で後続 task と親要件を再評価します。どちらも repository の共通の排他枠で直列実行します。

### Scheduled execution

利用するエージェントのスケジュール機能から、repository ごとに次の1回分の処理を起動します。既存実行をキャンセルして新しい実行で置き換えず、先の実行が終了するまで待つか、その回をスキップします。

```text
In repository <owner/repo>, run the following under one repository-wide concurrency slot:
1. Use $sync-issues in full reconciliation mode.
2. Only if it succeeds, use $pick-task.
3. If exactly one task is assigned for this run, use $implement-task for that issue.
4. Return the pull request URL and verification results, then stop.
Do not start review monitoring, automatic PR fixes, or merging.
Stop on unknown metadata, a setup blocker, a failed stage, or a conflicting execution.
Process at most one task in this run.
```

PR の作成結果が不明なら既存 PR を再検索し、重複作成しません。metadata が確認不能なときは後続段階へ進みません。

### Migration from body dependency declarations

旧運用の task 本文に `- Depends on: #123, #456` のような行がある repository は、次の順序で native issue dependencies へ移行します。移行中は対象 Issue から `automation:enabled` を外し、scheduled execution を停止しておきます。

1. `setup-workflow` で Issue statuses を確認し、固定 label を作成・検証する。
2. open な管理対象 task を列挙し、本文の依存宣言と想定する親 requirement を記録する。
3. 参照先 Issue が同じ repository に存在すること、自己参照や循環がないこと、親子関係が一意であることを確認する。不明な参照は推測で補わない。
4. native sub-issue の parent と native `blocked by` relationship を設定する。本文の依存宣言はまだ削除しない。
5. Issue を再取得し、`parent` と pagination を含む `blockedBy` の集合が手順2の記録と完全に一致することを確認する。
6. 完全一致した task だけ、本文から旧依存宣言と不要になった空の見出しを削除する。
7. 本文と native metadata をもう一度取得してから `sync-issues` を実行し、status が事実と一致することを確認する。

native relationship の設定、再取得、または照合に失敗した task では、本文の旧依存宣言を削除せず、`automation:enabled` も付けません。その task の自動実装は停止し、確認できた事実と失敗箇所を報告します。途中まで native relationship が設定された場合も自動化は停止したままにし、再取得した実状態と移行前の記録を比較してから同じ手順を再開します。

### Rollout and rollback

移行後は一度に全面開放せず、次の順で自動化を有効にします。

1. 全管理対象 Issue の native metadata、status、label を reconciliation で検証する。
2. native prerequisite をすべて満たした少数の Todo の task にだけ `automation:enabled` を付ける。
3. 共通 prompt を手動で1回実行し、reconciliation、担当設定、Pull Request、Issue close 後の後続 task 解放を確認する。
4. 問題がなければ、対象 requirement または task 群を段階的に増やす。

緊急停止するときは schedule を無効化し、未着手の対象 Issue から `automation:enabled` を外します。親子関係と依存関係は保持します。進行中の作業や PR は取り消さず、担当者が完了させるか、途中変更を確認して明示的に担当を解除します。再開時は `sync-issues` と少数 task での手動実行から確認します。

## Validation

`gh skill publish --dry-run` で全 skill を Agent Skills specification に対して、`claude plugin validate .` で marketplace の定義を検証します。skill を追加・改名・削除したときは、`.claude-plugin/marketplace.json` の各 plugin の `skills` と、`.claude/skills/` に symlink を置いている skill であればその symlink も更新します。

```sh
rg -n 'label[-]free|without (using|relying on) label[s]' README.md skills
rg -n 'Depends[ ]on' skills
rg -n 'Depends[ ]on' README.md
gh skill publish --dry-run
claude plugin validate .
```

最初の2つの検索は旧 workflow 方針が残っていないことを確認し、結果が0件になることを期待します。3つ目の検索結果はこの移行手順内の例示だけであることを確認します。

skill 名とディレクトリ名の一致、必須 frontmatter（`name` / `description`）、`allowed-tools` が文字列であること、install metadata（`metadata.github-*`）が混入していないことなどを検査します。`license` 未指定の warning は、リポジトリルートの `LICENSE` を正とするため許容します。

## Contributing

このリポジトリへの変更は topic branch から Pull Request を作成し、merge commit で `main` へ統合します。`main` への直接 commit は行いません。
