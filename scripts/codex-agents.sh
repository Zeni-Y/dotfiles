#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────
# Codex CLI 用の全体指示 (~/.codex/AGENTS.md) を標準出力に書く
#
# install.sh post から呼ばれる。配布元は Claude Code と同じ home/.claude/ で、
# ここでは読んで繋ぐだけにする (同じ内容を 2 か所に書くと片方が古くなるため)。
#
# 連結しているのは、codex が起動時に読む user スコープの指示が AGENTS.md の 1 枚だけで、
# Claude Code の rules/ のようなトピック分割を持たないため。
#
# 加工は 2 つ:
#   - HTML コメントを落とす。Claude Code は読み込み時に自分で除去するので人間向けの
#     注記を書いてあるが、codex は除去しないので指示として読まれてしまう
#   - ブランチ接頭辞 `claude/<topic>` を `codex/<topic>` に読み替える。
#     どちらのエージェントが切ったブランチかを `git branch` で見分けるため
# ─────────────────────────────────────────────────────────────
set -euo pipefail

src="$(cd "$(dirname "$0")/.." && pwd)/home/.claude"
files=(
    "$src/CLAUDE.md"
    "$src/rules/git-workflow.md"
    "$src/rules/git-worktree.md"
)

body=$(
    for f in "${files[@]}"; do
        printf '\n'
        # バイト列として扱えば足りるので、ロケール未生成の環境で perl が警告を出さないよう C にする
        LC_ALL=C perl -0pe 's/<!--.*?-->//gs' "$f"
    done | sed 's#claude/<topic>#codex/<topic>#g'
)

# 置換漏れを止める。共通ルール側の `claude/<topic>` という表記が変わると、
# sed が無言で何もしなくなり、Codex に `claude/` のまま配られてしまう。
if ! grep -qF 'codex/<topic>' <<<"$body"; then
    echo "codex-agents.sh: ブランチ接頭辞の置換が効いていない。home/.claude/ の \`claude/<topic>\` の表記を確認する" >&2
    exit 1
fi

cat <<'EOF'
# 全体指示 (Codex)

このファイルは dotfiles の `scripts/codex-agents.sh` が生成している。直接編集しない。

内容は Claude Code と共通の個人設定。読むときの前提だけ先に書く。

- 文中で `~/.claude/rules/*.md` を参照している箇所は、その内容をこのファイルの
  後半に連結してある。
- **ブランチは `codex/<topic>`** (Claude Code は `claude/<topic>`)。以下の記述は
  Codex 向けに置換済み。
- `claude --worktree <name>` は Claude Code 専用の機能なので使わない。worktree は
  `gwq add -b codex/<topic>` か `git worktree add` で作る。
EOF
printf '%s\n' "$body"
