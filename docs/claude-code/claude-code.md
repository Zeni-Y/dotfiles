# Claude Code — 指示ファイルの階層と dotfiles での配り方

Claude Code に「毎回同じことを言い直さない」ための仕組みと、
それをこのリポジトリからどう配っているかをまとめた資料です。

---

## 目次

1. [2 つの記憶: CLAUDE.md と auto memory](#1-2-つの記憶-claudemd-と-auto-memory)
2. [指示ファイルの階層](#2-指示ファイルの階層)
3. [rules/ — トピック分割とパススコープ](#3-rules--トピック分割とパススコープ)
4. [このリポジトリでの配り方](#4-このリポジトリでの配り方)
5. [ルールを足す・直す手順](#5-ルールを足す直す手順)
6. [リポジトリで管理しないもの](#6-リポジトリで管理しないもの)
7. [書き方の指針](#7-書き方の指針)
8. [ハマりどころ](#8-ハマりどころ)

---

## 1. 2 つの記憶: CLAUDE.md と auto memory

Claude Code のセッションは毎回まっさらなコンテキストから始まります。
それを越えて知識を運ぶ仕組みが 2 つあり、どちらもセッション開始時に読み込まれます。

| | CLAUDE.md / rules | auto memory |
| --- | --- | --- |
| 書く人 | **人間** | **Claude 自身** |
| 中身 | 守らせたいルール・規約 | 気づき・学習したパターン |
| 置き場所 | `~/.claude/`、リポジトリ | `~/.claude/projects/<project>/memory/` |
| 共有 | git / symlink で配れる | マシンローカル。リポジトリ単位 (worktree 間で共有) |
| このリポジトリでの扱い | **`home/.claude/` から symlink で配る** | 管理しない (→ [6 章](#6-リポジトリで管理しないもの)) |

どちらも「強制」ではなく**コンテキスト**です。必ず実行させたい処理
(コミット前に必ず lint を通す等) はルールではなく hook にします。

---

## 2. 指示ファイルの階層

読み込み順は**広いスコープから狭いスコープへ**。後に読まれたものほど強く効きます。

| スコープ | 場所 | 用途 |
| --- | --- | --- |
| Managed policy | Linux: `/etc/claude-code/CLAUDE.md` | 組織全体。個人設定では除外できない |
| **User** | `~/.claude/CLAUDE.md`, `~/.claude/rules/*.md` | **全プロジェクト共通の個人ルール** |
| **Project** | `<repo>/CLAUDE.md`, `<repo>/.claude/rules/*.md` | **そのリポジトリ固有。git で共有** |
| Local | `<repo>/CLAUDE.local.md` | 個人的なメモ。gitignore する |

さらに、作業ディレクトリから**上に向かって**各階層の `CLAUDE.md` が読まれ、
サブディレクトリのものは Claude がそのディレクトリのファイルを読んだときに追加されます。

判断基準はひとつだけです。

> **他のリポジトリでも同じことを言うか？ → Yes なら user スコープ、No ならリポジトリ側。**

`git worktree で作業する` `main に直接コミットしない` `日本語で答える` は前者。
`install.sh を worktree から実行しない` `ref/ を編集しない` は後者です。

---

## 3. rules/ — トピック分割とパススコープ

`CLAUDE.md` は 1 ファイル **200 行未満**が公式の目安です
(長いほどコンテキストを食い、追従率が落ちる)。溢れる分は `rules/` に切り出します。

```
~/.claude/
├── CLAUDE.md          # 常に読まれる。全体の方針と索引
└── rules/
    ├── git-worktree.md   # 常に読まれる
    ├── git-workflow.md   # 常に読まれる
    └── nix.md            # paths: に一致するファイルを読んだときだけ
```

frontmatter の `paths:` を書くと**そのグロブに一致するファイルを Claude が読んだときだけ**
読み込まれます。常時載せる必要のない細則はこれで節約できます。

```markdown
---
paths:
  - "README.md"
  - "docs/**/*.md"
---

# このリポジトリのドキュメントを書くとき
...
```

(このリポジトリの `.claude/rules/docs.md` の冒頭。user スコープの `rules/nix.md` も同じ形で、
`paths:` に `**/*.nix` / `**/flake.lock` を書いて `.nix` を読んだときだけ載るようにしている。)

`paths:` の無い rules は常に読まれるので、**分割自体はコンテキストの節約になりません**
(整理のためのもの)。節約したいなら `paths:` を付けるか、そもそも書かないかです。

`@path/to/file` 記法での import もありますが、こちらも起動時に展開されるので同様です。

---

## 4. このリポジトリでの配り方

`home/.claude/` が user スコープの配布元です。`home/` 以下は `./install.sh link` が
`~/` の同じ相対パスへ**ファイル単位で** symlink するので、置き場所がそのまま配布先になります。

```
home/.claude/
├── CLAUDE.md             # → ~/.claude/CLAUDE.md
└── rules/
    ├── git-worktree.md   # → ~/.claude/rules/git-worktree.md
    ├── git-workflow.md   # → ~/.claude/rules/git-workflow.md
    └── nix.md            # paths: **/*.nix (Nix を使う他のリポジトリ向け)
```

ディレクトリごとではなくファイル単位で張るのは、`~/.claude/` には Claude Code 自身が書く
`settings.json` / `projects/` などが同居するためです。ディレクトリを丸ごと
リポジトリに向けると、それらがリポジトリに混ざります。`rules/` もファイル単位なので、
`~/.claude/rules/` は実ディレクトリのままで、手でファイルを足すこともできます (8 章)。

Claude Code 本体は mise が入れます (`home/.config/mise/config.toml` の `claude`)。
自己更新は `DISABLE_AUTOUPDATER=1` (`home/.config/fish/conf.d/00-dotfiles.fish`) で止めていて、
更新は `mise upgrade claude` → `./install.sh tools` (abbr `mu`) です。勝手に入れ替わると `mise ls` の表示と実体がずれるためです。

同じ `home/.claude/` の中身は、`scripts/codex-agents.sh` が連結して Codex CLI 用の
`~/.codex/AGENTS.md` にもしています (→ [codex.md 4 章](../codex/codex.md#4-このリポジトリでの配り方))。

リポジトリ側 (project スコープ) はふつうに git で管理しています。

```
CLAUDE.md                    # dotfiles-nix 固有の方針
.claude/rules/
└── docs.md                  # paths: README.md, docs/**, docker/**, plans/**
```

---

## 5. ルールを足す・直す手順

### 全プロジェクト共通のルールを足す

```bash
# 1. dotfiles-nix で編集 (worktree を切ってから)
$EDITOR home/.claude/rules/<topic>.md

# 2. commit → PR → merge で本体のチェックアウトに入れる
#    (~/.claude/ の symlink は本体のチェックアウトを指しているので、worktree の編集はまだ見えない)

# 3. 新しいファイルを足したときだけ、本体のチェックアウトで symlink を張る
./install.sh link        # abbr: dfi でもよい
```

既存のファイルを直しただけなら 3. は要りません。本体のチェックアウトに入った時点で
`~/.claude/` から見える内容が変わります (symlink なので)。
Codex 用の `~/.codex/AGENTS.md` は生成物なので、こちらは `./install.sh post` で作り直します。

### リポジトリ固有のルールを足す

そのリポジトリの `CLAUDE.md` か `.claude/rules/<topic>.md` を編集してコミットするだけです。
`install.sh` も要りません。

### 反映を確認する

| 見たいもの | コマンド |
| --- | --- |
| どのファイルが実際に読み込まれたか | セッション内で `/context` の **Memory files** |
| 指示ファイルの一覧・編集 | セッション内で `/memory` |
| 配られた実体 | `ls -l ~/.claude/CLAUDE.md ~/.claude/rules/` (本体のチェックアウトの `home/.claude/` への symlink) |

---

## 6. リポジトリで管理しないもの

| 対象 | 理由 |
| --- | --- |
| `~/.claude/settings.json` | Claude Code 自身が `/config`・ログイン・`/memory` のトグルで書き換える。リポジトリに置くと、そのたびにマシンごとの差分が出る |
| `~/.claude/projects/<project>/memory/` (auto memory) | Claude がセッション中に書くファイル群。マシンローカルで良い |
| `~/.claude.json` | 認証情報とセッション状態 |

これは `~/.config/nvim` をリポジトリ管理外にしているのと同じ判断です
(→ [lazyvim.md 1 章](../editor/lazyvim.md#1-責務の分担))。
**「ツール自身が書き込むファイルはリポジトリで配らない」**を原則にしています。

Nix 版では「配ると読み取り専用の symlink になり書き込みが失敗する」のが理由でしたが、
今の symlink 先は書き込めるリポジトリなので、失敗はしない代わりにリポジトリが書き換わります。
固定したい設定項目が出てきたら `home/.claude/settings.json` として置くこともできますが、
CLI 側から変更するたびに `git status` に差分が出ることになります (未確認: Claude Code が
symlink 越しに書き込むか、実ファイルで置き換えるか)。

---

## 7. 書き方の指針

公式ガイドの要点と、この構成での運用方針です。

- **具体的に書く。** 「きれいに書く」ではなく「`rg` を使う。`grep -r` は使わない」。
  検証できる粒度まで落とすほど守られます。
- **短く保つ。** 1 ファイル 200 行未満。長い解説は `docs/` に置き、ルールからはリンクだけ張る。
- **矛盾を残さない。** user スコープとリポジトリ側で食い違うと、どちらが採用されるかは不定です。
  リポジトリ側には「共通ルールと違う部分」だけを書きます。
- **手順ではなくルールを書く。** 多段の手順や、特定の作業でしか要らないものは
  skill やコマンドに切り出す方が向いています。
- **HTML コメント (`<!-- ... -->`) はコンテキストに載る前に除去されます。**
  「この実体は dotfiles-nix にある」のような人間向けの注記はコメントで書けば
  トークンを消費しません。
- **必ず実行させたいことはルールではなく hook にする。** ルールは強制力を持ちません。

---

## 8. ハマりどころ

- **`~/.claude/CLAUDE.md` を編集するとリポジトリが書き換わる。**
  本体のチェックアウトの `home/.claude/CLAUDE.md` への symlink なので、`/memory` や
  エディタで直すと本体の `git status` に差分が出ます (Nix 版では読み取り専用で編集できなかった)。
  `main` に直接コミットしない運用なので、気づいたら worktree に移してから PR にします。
  その場の学習は auto memory に任せる方が無難です。
- **`~/.claude/rules/` は実ディレクトリで、中身だけが symlink。** そのマシン限りのルールを
  手でファイルとして置けます (リポジトリには入らない)。Nix 版では
  ディレクトリごと Nix store への symlink で、手で置けませんでした。
- **`home/.claude/rules/` に Markdown を足しただけでは配られない。**
  symlink はファイル単位なので、本体のチェックアウトで `./install.sh link` が要ります。
  逆に `home/` から消したファイルの symlink は、次の `link` が掃除します。
- **Nix 版から移行するとき `~/.claude/rules が symlink になっている` で止まる。**
  Home Manager がディレクトリごと Nix store に張っていた名残です。
  先に `home-manager uninstall` を実行します。
- **`paths:` の無い rules は常時読み込まれる。** 「分ければ軽くなる」わけではありません。
- **worktree では `.claude/settings.local.json` が付いてこない** (gitignore 済みのため)。
  `.claude/rules/` は git 管理下なので付いてきます。
- **`CLAUDE.md` は `/compact` 後に読み直されるが、サブディレクトリのものや
  `paths:` 付き rules は再注入されない。** 該当ファイルに触れた時点で再度読まれます。
- **サブエージェントは親の auto memory を引き継がない。** 共有したい前提は
  CLAUDE.md か rules に書きます。

---

## 関連ドキュメント

- [git-worktree.md](../git/git-worktree.md) — 並列エージェント運用と worktree のライフサイクル
- [codex.md](../codex/codex.md) — 同じ指示を Codex CLI にも読ませる仕組み
- [ref-tips.md](./ref-tips.md) — 他 dotfiles の Claude Code 周りの採用候補
- 一次情報: <https://code.claude.com/docs/en/memory>
