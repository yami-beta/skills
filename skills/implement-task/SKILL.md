---
name: implement-task
description: Implement a specified ready GitHub task through a verified pull request. Use for a task supplied by the user, an event, or pick-task; do not scan the backlog.
---

# Implement Ready Task

指定された task Issue を実装し、merge 時に task を close する Pull Request を作る。

## 着手条件

対象 repository と単一の task Issue が必要。未指定なら backlog を探索せず対象を要求する。Issue、親の設計、関連コメントと規約から実装範囲を把握する。同じ親の完了済み task の PR を読める範囲で確認し、親の設計や Issue より新しい判断があればそれに従う。

既存 branch と task を閉じる open PR を確認する。該当 PR があれば URL と状態を返して終了する。status が In review なのに該当 PR を確認できなければ、不整合を報告し、新規実装しない。以下は新規実装・再開の条件とする。

- task は open な native sub-issue で、単一の `kind:task` を持つ。新規着手は status が Todo の未担当 task に限定する。In progress の task は、自分だけが担当し、呼び出し元または利用者から同じ作業の継続と確認できる場合だけ再開する。
- native `blocked by` は全ページを取得して API の合計数と照合し、依存なしまたは全件 closed を確認する。取得不能、自己参照、循環、別 repository への依存を本文で代用しない。
- scheduled invocation は `automation:enabled` が必須。人間・明示的な event invocation にはこの gate を追加しない。

status は `GET /repos/{owner}/{repo}/planning-statuses` で Todo・In progress・In review の `id` を名前で特定し、Issue の `status.id` と比べる。書き込みは REST の `PATCH /repos/{owner}/{repo}/issues/{issue_number}` に `status` を名前で渡す。GitHub の自動遷移には頼らない。repository にこれらの status と `kind:task`、`automation:enabled` が必要。欠落時は更新せず `setup-workflow` が必要なことを返す。呼び出し元は repository 単位で定期・イベント・手動実行を直列化し、排他を確認できない自動実行は更新しない。

新規着手の場合は自分を assign し、status を In progress にする。コード変更前に再取得し、自分だけが担当する In progress、有効な親・依存・opt-in 条件、既存 PR なしを再確認する。確認できなければ実装しない。

## Attribution

利用者と実行環境の設定に従い、commit と PR の attribution をそれぞれ確認する。明示的に無効なら付けず、有効なら設定された表記を使う。名前・メールを推測せず、別エージェントの署名を流用しない。自動付与と重複させず、既存 contributor と Git author / committer を保持する。

利用可能なら `commit` と `pr-create` を使う。なくても上記を守り、作成後の実際の本文で確認する。表記不明や欠落は報告し、PR の補完は他の本文を保持する。commit の amend は明示的な許可が必要。

## Implementation and completion

task 専用 branch または worktree で、Issue の成果と受入条件を満たす変更を実装する。ユーザーの既存変更を保持し、repository 規約に従う。実装順序や調査方法は、利用者の指示と repository 規約に従い、指定がなければ task に応じて選ぶ。範囲外の refactor は混ぜない。

親の設計は全体像を示すもので、細部は決まっていない前提で読む。task の成果と親の決定に収まる細部は、コードと既存の挙動を根拠に自分で決める。受入条件の細部や、この task の中で完結する親の決定が実装と合わないと分かった場合は、成果を保ったまま、該当箇所と理由を示して PR で変更を提案する。成果、スコープ、公開 API、データ、セキュリティ、または他の task の前提を変えるものは利用者に確認する。利用者が既に決めた変更は再確認しない。対話できない自動実行を含め、確認できなければ変更せず、blocker として報告する。

合意した変更は Issue に書き戻す。親の `## 設計` は該当箇所を書き換えて理由と PR を添え、影響を受ける未着手の task の受入条件も合わせる。着手済みの task は書き換えず、影響を報告する。追記節にはせず、更新直前に本文を再取得して人手の追記と無関係な記述を保持する。分割の成果や依存が変わる場合は書き換えず、`plan-requirement` での再承認が必要なことを返す。Issue を更新できない実行環境では書き戻さず、更新が必要な箇所を PR 本文と報告に示す。

変更と受入条件に応じて test の追加・更新、lint、typecheck、build、手動確認を選ぶ。repository の必須チェックは実施する。diff をレビューし、今回の変更による失敗は修正して関連チェックを再実行する。外部要因や利用者の判断が必要で進められない場合は blocker と未検証事項を報告する。

完了には、以下が必要となる。

- task の変更を commit・push し、適用される attribution を実際のコミット本文で確認する。既存の同名 branch を上書きしない。
- PR 本文の冒頭で、この変更で何がどう変わるかを説明する。実装で決めた細部と、親の設計や受入条件から変えた点を理由とともに示し、リスクを添え、同じ repository の task を閉じる `Closes #<task-number>` を記載する。
- Checks で確認できる合否やテスト件数の転載は省く。検証については、レビュー判断に影響するときに、受入条件のどの挙動をどの経路で確認したか、どこが未確認かを書く。
- 作成した PR を再取得して attribution と close 対象を確認し、PR が ready for review なら task の status を In review にする。draft の PR なら In progress のままにする。Issue は merge 前に閉じず、担当者を保持する。

範囲外の独立した改善は根拠とともに保持し、PR と task の状態を確認した後、関連候補をまとめて最大3件まで `create-follow-up` へ渡す。候補なしなら呼び出さず、重複・作成失敗でも完成した PR を取り消さない。

PR 本文を引き継ぎ情報とし、追加の管理コメントは作らない。PR URL、変更概要、検証結果、follow-up、残った懸念を返して終了する。レビュー監視、CI の継続修正、merge は別途依頼された場合に扱う。

## Failure handling

- test failure や権限不足で完了できない場合、実施内容と blocker を Issue または呼び出し元へ明確に残す。途中変更を破壊的に捨てない。
- PR 作成結果が不明な timeout 後は、head branch と `Closes` 対象で検索してから再試行する。
- task が完了しなかった場合でも独立して再現できる follow-up 候補は終了時の報告で `create-follow-up` へ渡せるが、元 task の failure と blocker を先に報告する。
- task の要件を満たさない partial PR は、明示的な方針がない限り作らない。成果を満たしたうえで、理由を示して受入条件の細部を変えた PR は partial に当たらない。
- status 更新の直前に Issue を再取得し、更新後にも再取得して目標の status を確認する。label と `automation:enabled` は変更しない。workflow skill が status や label を作成してはならない。
- コード変更前に担当設定や In progress の確認に失敗したら実装しない。自分が追加した担当だけを安全に外せる場合は外し、`sync-issues` で状態を再計算する。
- コード変更後の中断では担当を保持し、変更場所と再開に必要な情報を呼び出し元へ返す。PR 作成後の status 更新失敗は `sync-issues` で修復し、PR を作り直さない。
