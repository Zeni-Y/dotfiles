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
5. [Nix で管理しないもの](#5-nix-で管理しないもの)
6. [ハマりどころ](#6-ハマりどころ)
7. [ほかのツールから user スコープの指示を追加する](#7-ほかのツールから-user-スコープの指示を追加する)

---

## 1. 何を入れているか

`home/codex.nix` の 1 モジュールだけです。

```nix
programs.codex = {
  enable = true;
  package = pkgs.codex;   # nixpkgs の Rust 実装。オーバーレイは不要
  # context は宣言しない。~/.codex/AGENTS.md は activation で組み立てる (4 章)
};
```

Claude Code は公式バイナリを入れるために `nix-claude-code` オーバーレイを足していますが、
Codex は nixpkgs 本体に `codex` があるので入力は増えません
(pinned な nixpkgs では 0.153.4。`nix flake update nixpkgs` で上がります)。

`codex` のほかに `codex-code-mode-host` と `logs_client` も PATH に入ります (0.153.4 で確認済み)。
名前が一般的すぎるので、他のツールと衝突していないか気になったら `which logs_client` で確認します。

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

Codex の認証情報は `~/.codex/auth.json` に保存されます。**Nix では配りません**
(→ [5 章](#5-nix-で管理しないもの))。switch 後に 1 回だけ実行します。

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
優先されます (home-manager の `programs.codex.contextOverride`)。一時的に共通ルールを
外したいときの逃げ道ですが、このリポジトリでは使っていません。

## 4. このリポジトリでの配り方

**配布元は `home/claude-code/` のままにして、`home/codex.nix` が読んで連結します。**
共通ルールを 2 箇所に書くと必ず片方が古くなるためです。

```
home/claude-code/CLAUDE.md            ─┐
home/claude-code/rules/git-workflow.md ├─ 連結 ─┐
home/claude-code/rules/git-worktree.md ─┘       ├─→ ~/.codex/AGENTS.md (実ファイル)
~/.codex/AGENTS.d/*.md (ほかのツール) ──────────┘
                                    ─→ ~/.claude/CLAUDE.md + ~/.claude/rules/
```

```nix
# home/codex.nix (抜粋)
agentsMd = lib.concatStringsSep "\n" (
  [ preamble ] ++ map (path: toCodexBranch (readWithoutComments path)) [
    ./claude-code/CLAUDE.md
    ./claude-code/rules/git-workflow.md
    ./claude-code/rules/git-worktree.md
  ]
);
```

- `readWithoutComments` は `builtins.split` で HTML コメントを落とします。
  人間向けの注記 (「実体は dotfiles-nix にある」など) を Codex に指示として
  読ませないためです ([3 章](#3-指示ファイルの階層))。
- `toCodexBranch` はブランチの接頭辞を `claude/<topic>` → `codex/<topic>` に読み替えます
  (`lib.replaceStrings`)。どちらのエージェントが切ったブランチか `git branch` で
  分かるようにするためです。置換は 1 箇所で済ませたいので、**共通ルール側では接頭辞を
  必ず `claude/<topic>` という同じ表記で書きます**。
- `preamble` は「このファイルは生成物」「`~/.claude/rules/*.md` への参照は後半に連結済み」
  「ブランチは `codex/<topic>`」「`claude --worktree` は使わない」の 4 点を先に書いています。
  連結すると元ファイル中の参照が宙に浮くためと、Claude Code 専用の逃げ道が
  そのまま残るためです。
- 置換漏れは `assertions` で評価時に落とします (`nix flake check` で気付ける)。
  `claude/<topic>` の表記が変わって `toCodexBranch` が無言で何もしなくなる事故を防ぐためです
  (壊して確認済み)。
- **`~/.codex/AGENTS.md` は Nix store への symlink ではなく実ファイルです。**
  `programs.codex.context` を使わず、activation (`home.activation.codexAgentsMd`) が
  `codex-agents-assemble` を実行して、上の共通部分の後ろに `~/.codex/AGENTS.d/*.md` を
  名前順に連結して書き出します。ほかのツールが指示を追加できるようにするためです
  (→ [7 章](#7-ほかのツールから-user-スコープの指示を追加する))。
- **`rules/nix.md` は入れていません。** あれは `paths:` 付きで「`.nix` を読んだときだけ
  載る」前提のルールなので、常時載る AGENTS.md には重すぎます。`.nix` を Codex に
  触らせたいリポジトリでは、そのリポジトリ側の `AGENTS.md` に書きます。

共通ルールを足す・直す手順は Claude Code 側と同じです
(→ [claude-code.md 5 章](../claude-code/claude-code.md#5-ルールを足す直す手順))。
`home/claude-code/` を編集して `git add` → `home-manager switch` すると、
`~/.claude/` と `~/.codex/AGENTS.md` の両方が同時に更新されます。

## 5. Nix で管理しないもの

**「ツール自身が書き込むファイルは Nix で配らない」**という原則は Claude Code と同じです。

| 対象 | 理由 |
| --- | --- |
| `~/.codex/config.toml` | TUI で選んだモデルや承認したコマンドの記憶が落ちる。Nix で配ると読み取り専用の symlink になって書き込みが失敗する |
| `~/.codex/auth.json` | `codex login` が書く認証情報 |
| `~/.codex/sessions/`, `history.jsonl` | セッションログ。マシンローカルで良い |

`config.toml` を宣言しないので、モデルや `sandbox_mode` の既定は Codex 本体の
既定値のままです。固定したくなったら `programs.codex.settings` に書けますが、
その項目は TUI から変更できなくなります。

一時的に変えたいだけなら `codex -c <key>=<value>` か、`programs.codex.profiles` で
`~/.codex/<name>.config.toml` を配って `codex --profile <name>` で選ぶ手もあります
(profiles は Nix 管理でも衝突しません。未使用)。

## 6. ハマりどころ

- **`codex update` は使わない。** バイナリは Nix store にあり書き込めません。
  上げるのは `nix flake update nixpkgs` (abbr: `nfu`) → `home-manager switch`。
- **`~/.codex/AGENTS.md` を直接編集しても、次の switch か `codex-agents-assemble` で消える。**
  共通ルールは `home/claude-code/` 側、ほかのツールの指示は `~/.codex/AGENTS.d/` に置きます
  (→ [7 章](#7-ほかのツールから-user-スコープの指示を追加する))。その場限りの指示はリポジトリの `AGENTS.md` に書きます。
- **この仕組みが生成していない実ファイルの `~/.codex/AGENTS.md` があると、
  `AGENTS.md.bak` に退避してから書き直す。** 1 行目が `# 全体指示 (Codex)` かどうかで
  見分けています。退避された内容は、必要なら `home/claude-code/` か `AGENTS.d/` に移します。
- **ブランチの接頭辞は `codex/<topic>`** です (Claude Code は `claude/<topic>`)。
  共通ルール側の表記は `claude/<topic>` のままで、`home/codex.nix` が置換しています。
  共通ルールに新しくブランチ名を書くときは、この表記を崩さないでください
  (崩すと置換から漏れて `claude/` のまま Codex に配られます)。
- **Claude Code と同じ worktree で同時に走らせない。** 片方の編集がもう片方の前提を壊します
  (→ [git-worktree.md](../git/git-worktree.md))。

## 7. ほかのツールから user スコープの指示を追加する

dotfiles-nix 以外のツール (タスク管理ツールの `install` など) が、自分の指示を
全プロジェクト共通で Codex に読ませたい場合の取り決めです。
Claude Code 側は [claude-code.md 9 章](../claude-code/claude-code.md#9-ほかのツールから-user-スコープのルールを追加する) にあります。

| 項目 | 取り決め |
| --- | --- |
| 置き場所 | `$CODEX_HOME/AGENTS.d/<ツールが決める名前>.md` (デフォルトは `~/.codex/AGENTS.d/`)。ディレクトリが無ければツールが作る |
| 形式 | 通常の Markdown ファイル 1 本。そのまま `AGENTS.md` の末尾に連結される。HTML コメントも除去されずに Codex に読まれる |
| 反映 | 置いた後に `codex-agents-assemble` を実行する (PATH に入っている)。実行しなくても次の `home-manager switch` で反映される |
| 順序 | ファイル名のバイト順 (`LC_ALL=C`)。共通部分が常に先頭 |
| 削除 | ファイルを削除して `codex-agents-assemble` を実行する |
| サイズ | 共通部分と全ファイルの合計を、project の `AGENTS.md` と合わせて 32 KiB (`project_doc_max_bytes` のデフォルト値) 未満に収める。超えるとスクリプトが警告し、超えた分は読まれない。合計に project 側が含まれるかは公式ドキュメントの「combined size」という記述からの推測で、未確認 |

サイズの目安：共通部分は元ファイルの合計で約 9 KB (2026-11 時点、`wc -c` で計測) です。
ほかのツールの指示が 11 KB なら合計は約 20 KB で、project の `AGENTS.md` に使える残りは約 12 KB です。

`~/.codex/AGENTS.md` に直接ブロックを差し込む方式は使えません。
次の switch か `codex-agents-assemble` で作り直され、差し込んだ内容が消えるためです。
ツールの `install` は `AGENTS.d/` に書いてから `codex-agents-assemble` を呼ぶ形にしてください。

### この方式にした理由

- Codex が user スコープで読む指示は `$CODEX_HOME/AGENTS.md` の **1 枚だけ**です。
  `AGENTS.override.md` は `AGENTS.md` を置き換えるだけで連結せず、
  include や `@import` もありません (公式ドキュメントの AGENTS.md の章で確認)。
  そのため、ほかのツールの指示も同じ 1 枚に入れる必要があります。
- `config.toml` の `model_instructions_file` は組み込みの指示そのものを置き換えるもので、
  追加には使えません。`developer_instructions` は追加の指示を書ける項目とされていますが (未確認)、
  `config.toml` は Codex 自身も書き換えるファイルなので、ほかのツールまで書き込むと
  競合しやすく、採用していません。
- `programs.codex.context` のままでは `AGENTS.md` が読み取り専用の symlink になり、
  ほかのツールは書き込めません。

### 確かめ方

```bash
mkdir -p ~/.codex/AGENTS.d
printf '# probe\n' > ~/.codex/AGENTS.d/zz-probe.md
codex-agents-assemble && tail -n 2 ~/.codex/AGENTS.md   # 末尾に "# probe" が出る
rm ~/.codex/AGENTS.d/zz-probe.md && codex-agents-assemble
```

---

## 関連ドキュメント

- [claude-code.md](../claude-code/claude-code.md) — 指示ファイルの階層と書き方の指針 (共通の考え方はこちら)
- [1password-direnv.md](../secrets/1password-direnv.md) — API キーを平文で置かずに渡す
- [git-worktree.md](../git/git-worktree.md) — 並列エージェント運用と worktree のライフサイクル
- 一次情報: <https://developers.openai.com/codex/config-reference> /
  home-manager の `programs.codex` オプション
