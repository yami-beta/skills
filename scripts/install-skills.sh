#!/usr/bin/env bash
# このリポジトリの skill を apm で user スコープ（~/.claude/skills）へ導入する。
# クラウドセッションの setup script から実行する想定。
#
#   curl -fsSL --retry 3 https://raw.githubusercontent.com/yami-beta/skills/main/scripts/install-skills.sh \
#     | bash -s -- pr-create pr-merge pr-resume || true
#
# 引数: 導入する skill 名（skills/ 配下のディレクトリ名）を1つ以上。
#       作業対象リポジトリの .claude/skills と同名の skill は重複するので指定しない。
# 環境変数:
#   SKILLS_REF   取得する ref（既定: main）
#   APM_VERSION  apm のバージョン（既定: 下記の固定値）
#
# クラウドセッションの proxy は api.github.com を 403 にするため、次の形を取る。
# - apm 本体: latest の解決は api.github.com を使うので、バージョンを固定する。
#   root では --prefix が必須。
# - skill: `apm install -g owner/repo` は api.github.com で存在確認をする。
#   ~/.apm/apm.yml を先に書いて `apm install -g` すると git だけで取得できる。

set -euo pipefail

# curl | bash で途中まで届いた内容が実行されないよう、全体を関数にして最後に呼ぶ。
main() {
  local repo=yami-beta/skills
  local ref="${SKILLS_REF:-main}"
  local apm_version="${APM_VERSION:-v0.39.4}"
  local prefix="$HOME/.local"

  if [ "$#" -eq 0 ]; then
    echo "usage: install-skills.sh <skill-name>..." >&2
    return 2
  fi

  local skill
  for skill in "$@"; do
    if ! [[ "$skill" =~ ^[a-z0-9]+(-[a-z0-9]+)*$ ]]; then
      echo "install-skills.sh: skill 名が不正です: $skill" >&2
      return 2
    fi
  done

  curl -fsSL --retry 3 "https://raw.githubusercontent.com/microsoft/apm/${apm_version}/install.sh" \
    | sh -s -- --prefix "$prefix" "@${apm_version}"
  export PATH="$prefix/bin:$PATH"

  # ~/.apm/apm.yml は指定した skill だけの内容で上書きする。
  mkdir -p "$HOME/.apm"
  {
    cat <<'EOF'
name: user
version: 1.0.0
targets: [claude]
dependencies:
  apm:
EOF
    for skill in "$@"; do
      printf '    - git: %s\n      path: skills/%s\n      ref: %s\n' "$repo" "$skill" "$ref"
    done
  } > "$HOME/.apm/apm.yml"

  apm install -g
}

main "$@"
