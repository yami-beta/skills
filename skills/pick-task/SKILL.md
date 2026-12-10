---
name: pick-task
description: Select and claim one ready, automation-enabled GitHub task. Use for scheduled or polling dispatch, not when a specific task is already supplied.
---

# Find Ready Task

定期実行・polling 用に実装可能な task を最大1件確保し、呼び出し元へ返す。指定 task の実装には `implement-task` を使う。

## 選択条件

対象は `kind:task` と `automation:enabled` を持ち、status が Todo の open Issue。親が指定されていればその sub-issue に絞る。`GET /repos/{owner}/{repo}/planning-statuses` で Todo と In progress の `id` を名前で特定し、Issue の `status.id` と比べる。repository にこれらの status、`kind:task`、`automation:enabled` がなければ、更新せず `setup-workflow` が必要なことを返す。

候補は `GET /repos/{owner}/{repo}/issues?state=open&labels=kind:task,automation:enabled` で取得し、応答の `status` で Todo に絞る。検索 API は反映の遅れとレート制限があるため候補の取得に使わない。status が未設定の Issue は候補にしない。旧 `workflow:*` label が付いた open Issue は status 方式への移行前とみなし、status にかかわらず候補にせず、移行が必要なことを報告する。

着手可能なのは、有効な native parent があり、依存がないか全件 closed、担当者・task を閉じる open PR がない task だけ。kind は1つを必要とする。依存は全ページを確認し、本文で代用しない。取得不能、不正な親、自己参照、循環、別 repository への依存がある候補は除外する。

候補一覧を全ページ取得し、取得完了を確認してから選ぶ。取得が不完全なら確保しない。優先順位は repository 規約に従い、なければ milestone due date、Issue 番号の昇順とする。

## 確保と完了

呼び出し元が repository 単位で定期・イベント・手動実行を直列化する。同じアカウントの別 session も重ねず、排他を確認できない自動実行は選択・更新しない。

選んだ1件を実行者に assign し、REST の `PATCH /repos/{owner}/{repo}/issues/{issue_number}` で `status` を `In progress` にする。label と opt-in は変更しない。更新後に再取得して依存・親・PR・status を再確認し、自分だけが担当する In progress と着手条件を確認できた場合だけ、Issue URL と選択理由を返す。

候補なしは `no actionable task` として正常終了する。確保失敗や結果不明なら dispatch せず実状態を確認する。コード変更前なら安全に外せる自分の追加担当だけを外し、`sync-issues` で状態を再計算する。

再開対象が明示された場合は同じ作業であることを確認して再利用する。同じアカウントというだけで引き継がず、中断 task は自動解放しない。
