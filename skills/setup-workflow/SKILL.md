---
name: setup-workflow
description: Prepare or verify the GitHub issue statuses and fixed labels the workflow needs. Use when adopting the issue workflow or repairing missing labels.
---

# Set Up GitHub Issue Workflow

認証済みの GitHub CLI または同等の API と label 管理権限を使い、対象 repository で workflow が使う Issue statuses を確認し、固定 label を準備する。Issue への適用や既存 Issue の migration は扱わない。

## Status contract

作業段階は GitHub の Issue statuses で表す。`GET /repos/{owner}/{repo}/planning-statuses` を取得し、次の open 状態の status がすべて含まれることを名前で確認する。404、取得失敗、いずれかの欠落では label も変更せず、Issue statuses が使えないことを報告する。

| Status | 意味 |
| --- | --- |
| Backlog | 未整理または planning 開始前 |
| Todo | 次の workflow を開始できる |
| In progress | planning、task 分割、実装のいずれかを実行中 |
| In review | task を閉じる Pull Request が作成済み |

## Label contract

| Name | Color | Description |
| --- | --- | --- |
| `kind:requirement` | `5319E7` | Requirement or parent issue managed by the issue workflow |
| `kind:task` | `1D76DB` | Implementation task managed by the issue workflow |
| `needs-input` | `FBCA04` | Requirement in progress that is waiting for human input or a decision |
| `automation:enabled` | `006B75` | Scheduled agents may process this issue |
| `origin:agent` | `BFDADC` | Created by an agent for later human triage |

## 更新条件と完了

全 label を取得し、表にある名前の欠落分だけを指定の色・説明で作る。`needs-input` がなく `workflow:needs-input` がある場合は、作り直さずに `workflow:needs-input` を `needs-input` へ改名し、色・説明も表に合わせる。改名なら付いている Issue が引き継がれるため。既存の同名 label は再作成しない。色・説明の違いは利用を妨げない presentation drift として報告し、明示的な修復依頼がある場合だけ更新する。表にない label は変更・削除しない。

旧 `workflow:*` label（`workflow:backlog`、`workflow:ready`、`workflow:blocked`、`workflow:in-progress`、`workflow:review`）は作成も削除もしない。閉じた Issue に残るものはどの workflow skill も参照しない。open Issue に旧 `workflow:*` が付いていれば、status 方式への移行が必要な Issue として URL を報告し、Issue は変更しない。移行は README の「Workflow metadata contract」にある対応表に従って行う。

作成後は Issue statuses と全固定 label の存在を再確認し、確認できた status、作成分・改名分・既存分・drift・未作成分、移行が必要な open Issue を報告する。timeout 後は実状態を確認してから不足分を補い、部分成功を取り消さない。

他の workflow skill は status や label の欠落を暗黙に補わず、このスキルによる setup を必要とする。setup は Issue に `automation:enabled` や `origin:agent` を付ける許可を意味しない。
