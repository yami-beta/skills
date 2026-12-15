---
name: sync-issues
description: Reconcile managed GitHub issue states and close completed requirements. Use after a task closes, to repair a specified issue, or to reconcile the managed backlog.
---

# Reconcile Issue State

GitHub 上の事実から管理対象 Issue の `kind:*`、Issue status、`needs-input` を整合し、完了した親要件を閉じる。取得順序や処理のまとめ方は対象に応じて選び、以下の判定規則と更新条件を守る。

## Scope and prerequisites

- **Event**: closed になった source task が指定された場合、その native `blocking` にある open task と native parent requirement が対象。PR merge だけでは完了とせず、Issue が実際に closed であることを確認する。
- **指定 Issue の修復**: open な管理対象 Issue が指定された場合、更新対象はその1件とする。親・依存・sub-issue・PR は判定に必要な範囲で参照する。status や label の修復だけの依頼で親の close 条件を満たした場合は、その旨を報告して open のままにする。
- **Reconciliation**: source がない場合、`kind:*` を持つ全 open Issue（status が未設定のものを含む）と、その親・sub-issue が対象。親のない `kind:task` も含める。

作業段階は Issue statuses で表す。`GET /repos/{owner}/{repo}/planning-statuses` で Backlog・Todo・In progress・In review の `id` を名前で特定し、Issue の `status.id` と比べる。書き込みは REST の `PATCH /repos/{owner}/{repo}/issues/{issue_number}` に `status` を名前で渡す。GitHub の自動遷移や人間の画面操作で status が変わっていても、以下の判定で事実から再計算する。

対象 repository にこれらの status と全固定 label（`kind:requirement`、`kind:task`、`needs-input`、`automation:enabled`、`origin:agent`）が必要。欠落時は Issue を変更せず `setup-workflow` が必要なことを返す。呼び出し元が repository 単位で定期・イベント・手動実行を直列化する。排他を確認できない自動実行は更新せず、手動実行も他の実行と重ねない。

## 判定の正本

親子関係と依存は GitHub native metadata、作業状況は assignee と task を閉じる open PR を使う。label や本文の依存表現から事実を推測しない。必要な一覧は pagination の最後まで取得し、API の合計数と照合する。不完全な取得や API failure は `unknown` として、その Issue を変更せず実装候補にも返さない。

native parent があれば task、parent がなく sub-issue があれば requirement。階層で決まらない場合は単一の kind を使い、矛盾・分類不能は変更しない。親のない `kind:task` は不正な task として扱う。closed Issue の status と label は判定にも更新にも使わず、完了判定には open/closed と close 理由を使う。

## Task の状態

必要な事実を確認できた open task に、上から最初に当てはまる状態を適用する。

| 事実 | status |
| --- | --- |
| task を閉じる ready for review の open PR がある | In review |
| task を閉じる draft の open PR がある、または担当者がいる | In progress |
| 上記がない | Todo |

draft の PR を In progress、ready for review の PR を In review とするのは、GitHub の自動遷移と同じ規則にそろえ、画面操作による変更と書き合わないようにするため。依存の有無では status を変えない。着手の可否は native dependency から判断する。task に `needs-input` が付いていれば外す。親・依存が不正な task、作業中または In review の task に open の依存がある場合、同じ task を閉じる open PR が複数ある場合は status を上の表どおりにしたうえで知らせる。不正とは親の欠落、自己参照、循環、別 repository への依存など、確認できた矛盾を指す。取得失敗とは区別して根拠を報告する。

## Requirement の状態と完了

親の `## 設計` 節（正本がリンク先の設計書ならその内容）と全 sub-issue を照合する。

| 事実 | status / label / 操作 |
| --- | --- |
| 未決事項がある、または既存 sub-issue と計画の対応に余分・曖昧さがある | In progress ＋ `needs-input` |
| completed 以外の理由で閉じた sub-issue がある | In progress ＋ `needs-input` |
| 承認済み計画の未作成分だけが残り、分割処理の継続中と確認できる | In progress を保持（`needs-input` を外す） |
| 既存 sub-issue があるが計画の成果に欠落があり、分割処理の継続中と確認できない | In progress ＋ `needs-input` |
| 計画と対応する sub-issue があり、1件以上 open | In progress（`needs-input` を外す） |
| 未決事項がなく、計画の全成果に過不足なく対応する1件以上の sub-issue がすべて completed で closed | 親を completed として close |
| sub-issue がなく、課題と解決・分割が揃い、未決事項が「なし」 | Todo（`needs-input` を外す） |
| 設計が未完成 | 既存の In progress（`needs-input` の有無を含む）を保持、それ以外は Backlog（`needs-input` を外す） |

上から判定し、どの条件にも当てはまらなければ状態を保持して理由を報告する。設計の「実装で詰める事項」は未決事項に数えない。`needs-input` は open で In progress の requirement にだけ残す。not planned を含む場合や、分割途中の一部 task だけが完了した場合は親を閉じない。情報の取得失敗は計画の不一致と区別し、status も label も変更しない。

## Update contract

- 更新直前に判定の根拠を再確認し、更新後に結果と根拠の整合を確認する。特に親の close は最新の設計と全 sub-issue で完了条件を満たす場合だけ行う。
- open Issue は `kind:*` を1つ、status を判定どおりに1つ、`needs-input` を判定どおりに持つよう正規化し、一致していれば変更しない。status は open 状態のものだけを書き、close は Issue の state で行う。無関係な label、`automation:enabled`、担当者、親子関係、依存は変更しない。追加の管理コメントは作らない。
- timeout や部分失敗後は実状態を確認してから復旧を判断する。結果不明の操作を繰り返さず、競合が続く、または安全な復旧を判断できない場合はその Issue の更新を止める。

## Completion

確認可能な対象を処理し、変更・close の結果と根拠、判断や復旧が必要な Issue を URL 付きで報告する。確認不能・競合と、確認できた不正・計画の不一致を区別する。一部が失敗しても独立して処理できる対象は継続し、呼び出し元には部分失敗を明示する。候補なしは正常終了とする。

Event では、更新後に status が Todo、親・依存に不正がなく、全依存が closed または依存なし、担当者・open PR なしと確認できた直接の後続 task を返す。呼び出し元は明示的な event invocation として `implement-task` へ渡せる。Reconciliation では対象の状態を報告し、scheduled dispatch の `automation:enabled` gate は維持する。このスキル自身は実装を開始しない。
