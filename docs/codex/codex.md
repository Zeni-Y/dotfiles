# Codex CLI — 導入・認証・AGENTS.md の配り方

OpenAI の [Codex CLI](https://github.com/openai/codex) をこのリポジトリからどう入れ、
全体指示 (`~/.codex/AGENTS.md`) をどう配っているかをまとめた資料です。
Claude Code 側の考え方は [claude-code.md](../claude-code/claude-code.md) にあります。

---

## 目次

1. [何を入れているか](#1-何を入れているか)
2. [認証](#2-認証)
3. [指示ファイルの階層](#3-指示ファイルの階層)
4. [このリポジトリでの配り方](#4-このリポジトリでの配り方)
5. [リポジトリで管理しないもの](#5-リポジトリで管理しないもの)
6. [ハマりどころ](#6-ハマりどころ)

---

## 1. 何を入れているか

関わるのは 2 つだけです。

| 何を | どこで |
| --- | --- |
| `codex` 本体 | mise。`home/.config/mise/config.toml` の `codex = "latest"` |
| 全体指示 `~/.codex/AGENTS.md` | `./install.sh post` が `scripts/codex-agents.sh` で生成 (→ [4 章](#4-このリポジトリでの配り方)) |

版は基本 `latest` で、上げるときは `mise upgrade codex` → `./install.sh tools` (abbr の `mu` は全ツールで両方やる)。
mise のレジストリの `codex` がどの配布物 (GitHub Releases のビルド済みバイナリか npm か) を
引くかは未確認です。

Nix 版 (nixpkgs の 0.153.4) では `codex` のほかに `codex-code-mode-host` と `logs_client` も
PATH に入っていました。mise 版で同じかは未確認です。名前が一般的すぎるので、
他のツールと衝突していないか気になったら `which logs_client` で確認します。

主なサブコマンドは次のとおりです (`codex --help` の抜粋)。

| コマンド | 用途 |
| --- | --- |
| `codex` | 対話 TUI を起動。`codex "<prompt>"` で最初の指示を渡せる |
| `codex exec "<prompt>"` | 非対話実行 (CI やスクリプト向け) |
| `codex resume` / `codex fork` | 過去セッションの再開・分岐 |
| `codex review` | 変更のレビューを非対話で回す |
| `codex doctor` | インストール・config・認証の健康診断 |
| `codex login` / `logout` | 認証 (→ [2 章](#2-認証)) |

承認とサンドボックスは起動時に選べます。

```bash
codex -s read-only            # サンドボックス: read-only / workspace-write / danger-full-access
codex -a on-request           # 承認: untrusted / on-request / never
codex -m <model>              # モデルを一時的に変える
codex -c model_reasoning_effort=high   # config.toml の値を 1 回だけ上書き
```

## 2. 認証

Codex の認証情報は `~/.codex/auth.json` に保存されます。**リポジトリでは配りません**
(→ [5 章](#5-リポジトリで管理しないもの))。`./install.sh` の後に 1 回だけ実行します。

```bash
codex login          # ChatGPT アカウントでブラウザ認証
codex login status   # 現在の認証状態
codex logout
```

ブラウザを開けないリモートホストでは `codex login --device-auth` があります (未確認)。
WSL2 は Windows 側のブラウザが開くので通常の `codex login` で足ります (未確認)。

API キーで入る場合は **stdin 経由**です。引数に書くと履歴に残るので使いません。

```bash
op read "op://Private/OpenAI/credential" | codex login --with-api-key
```

`op` は 1Password CLI です (→ [1password-direnv.md](../secrets/1password-direnv.md))。
`OPENAI_API_KEY` を `.env` に平文で置く運用はしません。

## 3. 指示ファイルの階層

Codex が読む指示は `AGENTS.md` という 1 種類だけで、**広いスコープから狭いスコープへ**
重ねて読まれます。

| スコープ | 場所 | 用途 |
| --- | --- | --- |
| **User** | `$CODEX_HOME/AGENTS.md` (既定 `~/.codex/AGENTS.md`) | **全プロジェクト共通の個人ルール** |
| Project | `<repo>/AGENTS.md` | そのリポジトリ固有。git で共有 |
| サブディレクトリ | `<dir>/AGENTS.md` | そのディレクトリを触るときだけ |

Claude Code との違いは 2 点です。

- **`rules/` に相当する仕組みが無い。** frontmatter の `paths:` で「該当ファイルを
  読んだときだけ載せる」ような分割ができません。user スコープは 1 枚に収める必要があります。
- **HTML コメントが除去されない。** Claude Code はコンテキストに載せる前に
  `<!-- ... -->` を落としますが、Codex はそのまま読みます。

なお `$CODEX_HOME/AGENTS.override.md` を置くと同じディレクトリの `AGENTS.md` より
優先されます。一時的に共通ルールを外したいときの逃げ道ですが、このリポジトリでは使っていません。

## 4. このリポジトリでの配り方

**配布元は Claude Code と同じ `home/.claude/` にして、`scripts/codex-agents.sh` が読んで連結します。**
共通ルールを 2 箇所に書くと必ず片方が古くなるためです。

```
home/.claude/CLAUDE.md              ─┐
home/.claude/rules/git-workflow.md   ├─ 連結 (codex-agents.sh) ─→ ~/.codex/AGENTS.md (167 行。実ファイル)
home/.claude/rules/git-worktree.md  ─┘
                                    ─→ symlink (install.sh link) ─→ ~/.claude/CLAUDE.md + ~/.claude/rules/
```

`./install.sh post` が `scripts/codex-agents.sh` の標準出力を `~/.codex/AGENTS.md` に書きます。
連結するファイルはスクリプト冒頭の `files=(...)` 配列に列挙しています。

- HTML コメントは `perl -0pe 's/<!--.*?-->//gs'` で落とします。
  人間向けの注記 (「実体は dotfiles の home/.claude/CLAUDE.md」など) を Codex に指示として
  読ませないためです ([3 章](#3-指示ファイルの階層))。
- ブランチの接頭辞を `sed` で `claude/<topic>` → `codex/<topic>` に読み替えます。
  どちらのエージェントが切ったブランチか `git branch` で分かるようにするためです。
  置換は 1 箇所で済ませたいので、**共通ルール側では接頭辞を必ず `claude/<topic>` という
  同じ表記で書きます**。
- 先頭の前置きに「このファイルは生成物」「`~/.claude/rules/*.md` への参照は後半に連結済み」
  「ブランチは `codex/<topic>`」「`claude --worktree` は使わない」の 4 点を書いています。
  連結すると元ファイル中の参照が宙に浮くためと、Claude Code 専用の逃げ道が
  そのまま残るためです。
- 置換漏れは、出力に `codex/<topic>` が 1 つも無ければスクリプトが exit 1 で止めます
  (`install.sh post` もそこで止まる)。`claude/<topic>` の表記が変わって `sed` が無言で
  何もしなくなる事故を防ぐためです。
- `home/.claude/rules/` に**新しいファイルを足しても自動では連結されません**。
  常時載せたいルールなら `scripts/codex-agents.sh` の `files=(...)` にも足します。
  `paths:` 付きの「該当ファイルを読んだときだけ」のルール (`rules/nix.md` がこれ) は、
  常時載る AGENTS.md には重すぎるので足しません。`.nix` を Codex に触らせたいリポジトリでは、
  そのリポジトリ側の `AGENTS.md` に書きます。

> `scripts/codex-agents.sh` を手で流して 167 行が出ること、HTML コメントが残らないこと、
> `codex/<topic>` に置換されることは確認済み。

共通ルールを足す・直す手順は Claude Code 側と同じです
(→ [claude-code.md 5 章](../claude-code/claude-code.md#5-ルールを足す直す手順))。
ただし **Claude Code 側は symlink なので即反映されるのに対し、`~/.codex/AGENTS.md` は
生成物なので `./install.sh post` を流すまで古いまま**です。

## 5. リポジトリで管理しないもの

**「ツール自身が書き込むファイルはリポジトリで配らない」**という原則は Claude Code と同じです。

| 対象 | 理由 |
| --- | --- |
| `~/.codex/config.toml` | TUI で選んだモデルや承認したコマンドの記憶を Codex が書き込む。リポジトリに置くと、そのたびにマシンごとの差分が出る |
| `~/.codex/auth.json` | `codex login` が書く認証情報 |
| `~/.codex/sessions/`, `history.jsonl` | セッションログ。マシンローカルで良い |

`config.toml` を配らないので、モデルや `sandbox_mode` の既定は Codex 本体の
既定値のままです。

一時的に変えたいだけなら `codex -c <key>=<value>` を使います。
`~/.codex/config.toml` の `[profiles.<name>]` に組を書いて `codex --profile <name>` で選ぶ手もあります
(未使用・未確認)。

## 6. ハマりどころ

- **`codex update` は使わない。** バイナリは mise が版を管理しているので、
  自己更新で差し替えると `mise ls` の表示と実体がずれます。上げるのは `mise upgrade codex` → `./install.sh tools`。
- **`~/.codex/AGENTS.md` を直接編集しても、次の `./install.sh post` で上書きされる。**
  生成物です (退避もしない)。直すのは `home/.claude/` 側です。
  その場限りの指示はリポジトリの `AGENTS.md` に書きます。
- **Nix 版から移行すると `~/.codex/AGENTS.md` が Nix store への symlink のまま残っている。**
  `install.sh post` が消してから書き直すので、何もしなくてよい。
- **ブランチの接頭辞は `codex/<topic>`** です (Claude Code は `claude/<topic>`)。
  共通ルール側の表記は `claude/<topic>` のままで、`scripts/codex-agents.sh` が置換しています。
  共通ルールに新しくブランチ名を書くときは、この表記を崩さないでください
  (崩すと置換から漏れて `claude/` のまま Codex に配られます)。
- **Claude Code と同じ worktree で同時に走らせない。** 片方の編集がもう片方の前提を壊します
  (→ [git-worktree.md](../git/git-worktree.md))。

---

## 関連ドキュメント

- [claude-code.md](../claude-code/claude-code.md) — 指示ファイルの階層と書き方の指針 (共通の考え方はこちら)
- [1password-direnv.md](../secrets/1password-direnv.md) — API キーを平文で置かずに渡す
- [git-worktree.md](../git/git-worktree.md) — 並列エージェント運用と worktree のライフサイクル
- 一次情報: <https://developers.openai.com/codex/config-reference>
