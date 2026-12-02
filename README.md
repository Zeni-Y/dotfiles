# dotfiles

Linux（Ubuntu / Docker / **root 権限のない共有サーバー**）の開発環境を統一的に整えるための dotfiles です。

管理者権限（`sudo`）が必要なパッケージと、不要なツール・設定ファイルを分離して管理しているため、root 権限のない共有サーバーでもそのまま導入できます。

> **詳細ドキュメント**: 各ツールの使い方や個別ガイドは [docs/](docs/README.md) にまとめています。

---

## 目次

1. [主な機能・含まれるツール](#1-主な機能含まれるツール)
2. [初回セットアップ](#2-初回セットアップ)
3. [セットアップ後の設定（任意）](#3-セットアップ後の設定任意)
4. [日常の運用](#4-日常の運用)
5. [カスタマイズ方法（どこに何を追加するか）](#5-カスタマイズ方法どこに何を追加するか)
6. [仕組みとディレクトリ構成](#6-仕組みとディレクトリ構成)
7. [よくあるトラブルと対処法](#7-よくあるトラブルと対処法)
8. [詳細ドキュメント一覧](#8-詳細ドキュメント一覧)

---

## 1. 主な機能・含まれるツール

| カテゴリ | 内容 | 詳細 |
| --- | --- | --- |
| シェル | 対話 bash から fish へ自動切り替え。fisher によるプラグイン管理（autopair / sponge / fzf.fish / **pure** プロンプト）、git・herdr・dotfiles 用の短縮入力（abbreviation） | [fish の補完と短縮入力](docs/shell/fish-abbr.md) |
| Git / GitHub | `pull.rebase` と `push.autoSetupRemote` を既定で有効化。GitHub との通信は HTTPS + `gh` CLI の認証を使用（コミット署名は行わない） | [GitHub 認証の方針](docs/git/github-auth.md) |
| リポジトリ / worktree 管理 | `ghq` + `gwq` で clone も worktree も `~/ghq` 配下に集約。`dev` でリポジトリ間をあいまい検索移動、`gwq add` / `gwq cd` で同一リポジトリの worktree 間を移動 | [git worktree 運用ガイド](docs/git/git-worktree.md) |
| ターミナルマルチプレクサ | [herdr](https://herdr.dev/)（prefix: `Ctrl-q`、セッション永続化、Catppuccin テーマ）。手元のローカル端末の設定は対象外 | [herdr の使い方](docs/terminal/herdr.md) |
| エディタ | Neovim + [LazyVim](https://www.lazyvim.org/)。初回セットアップ時に starter を自動配置し、以降はユーザー側で自由にカスタマイズ可能 | [Neovim + LazyVim ガイド](docs/editor/lazyvim.md) |
| CLI ツール | `bat` / `eza` / `fzf` / `zoxide` / `direnv` / `gh` / `op`（1Password） / `lazygit` / `ripgrep` / `fd` / `jq` / `yq` / `yazi` / `btop` / `uv` など | [`home/.config/mise/config.toml`](home/.config/mise/config.toml) |
| 秘密情報管理 | 1Password CLI（`op`）+ `direnv` の `use op`。平文の `.env` をディスクに置かず、`op://...` 参照のみをリポジトリで管理 | [1Password + direnv ガイド](docs/secrets/1password-direnv.md) |
| AI コーディングエージェント | Claude Code・Codex CLI・Antigravity CLI（`agy`）。全プロジェクト共通の指示を `home/.claude/` で一元管理し、Claude Code と Codex の両方に配布 | [Claude Code](docs/claude-code/claude-code.md) / [Codex CLI](docs/codex/codex.md) |
| 文書作成・プレビュー | リモートの Markdown / HTML / 画像 / PDF / 音声をローカルブラウザで見る自作コマンド `hiraku`、日本語 LaTeX（`latexmk`）、LibreOffice による pptx 確認 | [hiraku](docs/cli/hiraku.md) / [latexmk](docs/cli/latexmk.md) |

---

## 2. 初回セットアップ

### 前提条件

- Linux 環境（Ubuntu / Debian 系、または共有サーバー）
- `git` と `curl` が利用できること
  - `perl`（Codex 用指示ファイルの生成）と `python3`（`hiraku` コマンド）もあると全機能が利用できます

### 環境ごとの進め方

| 環境 | 進め方 |
| --- | --- |
| Ubuntu など（`sudo` あり） | 下の手順で `./install.sh` を実行し、ステップ 1（システムパッケージ）で `y` を選択 |
| 共有サーバー（`sudo` なし） | 下の手順で `./install.sh` を実行し、ステップ 1 で `n` を選択（管理者権限不要の項目のみ導入） |
| Docker 開発環境 | [docker/working/README.md](docker/working/README.md) を参照（イメージビルド時に自動適用） |

リモート接続先の Ubuntu や共有サーバーでの詳しい手順は [docs/setup/ubuntu.md](docs/setup/ubuntu.md) もあわせてご覧ください。

### セットアップ手順

```bash
# 1. リポジトリを clone する
#    ghq の標準レイアウトに配置します（worktree から install.sh を実行するとエラーになります）
git clone https://github.com/Zeni-Y/dotfiles.git ~/ghq/github.com/Zeni-Y/dotfiles
cd ~/ghq/github.com/Zeni-Y/dotfiles

# 2. 個人情報を編集する（自分のフォークとして使う場合）
$EDITOR user.env

# 3. 対話形式でセットアップを実行する
#    各ステップの実行内容が表示されるので、y / n で確認しながら進めます
./install.sh

# 4. 新しいシェルを起動する（bash から fish に自動で切り替わります）
exec bash
```

### `./install.sh` が行う処理

`./install.sh` は何度実行しても安全です。引数なしで実行すると、以下の順に確認しながら処理を進めます。

| ステップ | サブコマンド名 | 内容 | 既定 |
| --- | --- | --- | --- |
| 1. システムパッケージ | `system` | `packages/apt*.txt` の不足パッケージをグループ（`base` / `office` / `tex`）ごとに表示し、`sudo apt-get` で導入するか確認 | `n` |
| 2. 設定ファイルの配置 | `link` | `home/` 以下を `~/` へファイル単位でシンボリックリンク。`~/.bashrc` に読み込み用の 1 行を追記し、`user.env` から Git の個人設定を生成 | `Y` |
| 3. CLI ツールの導入 | `tools` | `mise` を導入して各種 CLI ツールをインストールし、`~/.local/bin` へリンク。完了後に GitHub へのログイン有無を確認 | `Y` |
| 4. 初期設定・生成物 | `post` | fish プラグイン（fisher）・`gwq` の fish 統合・LazyVim starter・Codex 用の `~/.codex/AGENTS.md` をセットアップ | `Y` |
| 5. 状態確認 | `check` | 不足しているツールや未リンクの設定ファイルを一覧表示（ファイルの変更は行いません） | 自動実行 |

### 実行時のポイント

- **確認を省略して実行したい場合**: `./install.sh -y` を実行すると、root 権限が不要なステップ（`link` → `tools` → `post` → `check`）を確認なしで一気に実行します（`system` はスキップされます）。Docker ビルドなど端末のない環境でも同じ動作になります。
- **特定のステップだけ実行したい場合**: `./install.sh link` や `./install.sh tools` のようにサブコマンド名を指定できます（個別指定時は確認を挟みません）。
- **GitHub API のレート制限について**: ステップ 3 では `mise` がツールのバージョン確認に GitHub API を使用します。未認証だと 1 時間あたり 60 回の制限に達し、一部ツールの取得に失敗することがあります。ステップ 3 の最後に出る確認で `gh auth login` を行うと、失敗したツールを認証トークン付きで自動的に再試行します（すでに `gh` でログイン済みの場合は最初からそのトークンを利用します）。
- **`mise` 本体の検証**: `./install.sh` は `curl | sh` を使わず、GitHub Releases から指定バージョンのバイナリを取得し、`SHASUMS256.txt` で SHA-256 を検証したうえで `~/.local/bin/mise` に配置します。

> **動作確認状況**: 対話フローおよび `system` / `link` / `check` は仮の `HOME` ディレクトリで動作確認済みです。`tools`（`mise` によるツール導入）・`post`・Docker イメージのビルドは、対話式への変更後の実機確認が未確認です。

---

## 3. セットアップ後の設定（任意）

必要に応じて、セットアップ完了後に以下を実行してください。

| 用途 | 手順 | 詳細 |
| --- | --- | --- |
| GitHub への push / private リポジトリの利用 | `gh auth login` を実行（`./install.sh` のステップ 3 完了時にも確認が出ます） | [GitHub 認証の方針](docs/git/github-auth.md) |
| 1Password CLI による秘密情報の管理 | `op account add` でアカウント登録後、`opsi`（`op signin \| source`）でサインイン | [1Password + direnv ガイド](docs/secrets/1password-direnv.md) |
| Codex CLI の利用 | `codex login` で認証 | [Codex CLI ガイド](docs/codex/codex.md) |
| root 権限なしで日本語 LaTeX を使う | `./scripts/texlive.sh` を実行して `~/.local/texlive` へ導入 | [latexmk ガイド](docs/cli/latexmk.md) |

---

## 4. 日常の運用

fish には運用コマンドの短縮入力（abbreviation）を用意しています。カッコ内が短縮入力です。

| やりたいこと | コマンド（fish 短縮入力） |
| --- | --- |
| 既存の設定ファイルを修正する | リポジトリ内のファイルを編集するだけ（シンボリックリンクのため即反映。シェルや対象ツールを再起動してください） |
| `home/` にファイルを追加・削除した | `./install.sh link`（`dfi link`）。`dfi` のみだと対話形式で全ステップを実行 |
| `user.env` を編集した | `./install.sh link` |
| `home/.config/mise/config.toml` にツールを追加した | `./install.sh tools` |
| ツールを更新する / 古いツールを確認する | `mise upgrade && ./install.sh tools`（`mu` で両方実行） / 確認は `mise outdated`（`mo`） |
| `mise` 本体を更新する | `mise self-update` |
| システムパッケージ（`packages/`）を追加した | `./install.sh system` |
| 環境の状態や不足を確認する | `./install.sh check`（`dfc`） |
| 設定を以前の状態に戻す | `git log` / `git revert` を使用（世代ロールバック機能はありません） |

---

## 5. カスタマイズ方法（どこに何を追加するか）

| 追加・変更したいもの | 編集する場所 | 反映コマンド |
| --- | --- | --- |
| root 不要で導入できる CLI ツール | `home/.config/mise/config.toml` | `./install.sh tools` |
| root が必要なシステムパッケージ | `packages/apt.txt`（任意グループは `packages/apt-<group>.txt` を追加し、`install.sh` の `GROUP_DESC` に説明を記載） | `./install.sh system` |
| ツールの設定ファイル | `home/.config/<tool>/...` | 新規追加時のみ `./install.sh link` |
| fish の環境変数・PATH | `home/.config/fish/conf.d/00-dotfiles.fish`（bash 側は `home/.config/dotfiles/bashrc`） | シェル再起動 |
| fish の短縮入力（abbreviation） | `home/.config/fish/conf.d/abbr.fish` | シェル再起動（または `source`） |
| fish の関数 | `home/.config/fish/functions/<name>.fish` | 新規追加時のみ `./install.sh link` |
| fish プラグイン | `home/.config/fish/fish_plugins` | `fisher update`（または `./install.sh post`） |
| 個人情報（Git の名前・メールなど） | `user.env` | `./install.sh link` |
| Claude Code / Codex 共通の指示 | `home/.claude/`（Codex 側へ新しいファイルを含める場合は `scripts/codex-agents.sh` にも追加） | Claude は新規追加時のみ `./install.sh link`、Codex は `./install.sh post` |

### 基本ルール: ファイル単位でシンボリックリンクする

`~/.config/fish/` や `~/.claude/` には、ツール自身が生成・更新するファイル（`fish_variables` / `settings.json` / `projects/` など）が同居します。ディレクトリごとリンクするとそれらがリポジトリに混ざってしまうため、**必ずファイル単位でシンボリックリンクを張る**設計にしています。

---

## 6. 仕組みとディレクトリ構成

### 3 つの管理方式

このリポジトリは、次の 3 つの仕組みを組み合わせて環境を構築します。

1. **mise（CLI ツール管理・root 不要）**  
   ビルド済みバイナリを導入し、実体を `~/.local/bin` へシンボリックリンクします。`mise` はインストール・更新時のみ動作し、普段のコマンド実行時には経由しません（実行時オーバーヘッドを避けるため、shims や `mise activate` は使用していません）。
2. **ファイル単位のシンボリックリンク（設定管理・root 不要）**  
   `home/` 以下のファイルを `~/` の同じ相対パスへファイル単位でリンクします。
3. **apt パッケージ一覧（システム基盤・root 必要）**  
   コンパイラやロケールなど管理者権限が必要なパッケージだけを `packages/apt*.txt` に分離しています。

> **移行の経緯**: 以前は Nix Flakes + Home Manager で管理していましたが、root 権限のない共有サーバーで使えない点や Docker での `nix-daemon` 管理の負担から、現在の構成へ移行しました。経緯と比較の詳細は [plans/nixless-mise-symlink-redesign.md](plans/nixless-mise-symlink-redesign.md) を参照してください。

### 4 つの層（L0〜L3）の役割分担

| 層 | 内容 | root 権限 | 管理場所 / 実行コマンド |
| --- | --- | --- | --- |
| **L0: システム** | `git`・コンパイラ・ロケール・`python3`・LibreOffice・日本語フォント | **必要** | `packages/apt*.txt` → `./install.sh system` |
| **L1: ツール** | `fish` / `neovim` / `herdr` / `claude` / `codex` / `agy` などの CLI 全般 | 不要 | `home/.config/mise/config.toml` → `./install.sh tools` |
| **L2: 設定** | fish / git / herdr / Claude Code 共通指示などの設定ファイル | 不要 | `home/` → `./install.sh link` |
| **L3: 生成物** | Git の個人設定・Codex の `AGENTS.md`・fish プラグイン・`gwq` の fish 統合 | 不要 | `./install.sh link` / `./install.sh post` |

root 権限のない環境では L0 をスキップして L1〜L3 だけを導入します。L0 に依存する一部機能（LibreOffice による pptx 確認など）はその環境では利用できませんが、その他のツールやシェル環境は問題なく動作します。TeX Live は root 権限なしでも導入できるため、`scripts/texlive.sh` を別途用意しています。

### ディレクトリ構成

```text
.
├── install.sh                 # セットアップの入口（何度実行しても安全）
├── user.env                   # 個人情報（Git のコミッタ名・メール・GitHub ユーザー名）
├── home/                      # ~/ にファイル単位でシンボリックリンクする設定ファイル群
│   ├── .config/
│   │   ├── mise/config.toml   # L1: CLI ツール一覧
│   │   ├── fish/              # config.fish / conf.d / functions / fish_plugins
│   │   ├── dotfiles/          # bash 向け設定（~/.bashrc から 1 行で読み込み）
│   │   ├── git/ gh/ bat/ direnv/ gwq/ herdr/ herdr-core/ fontconfig/
│   │   └── nvim/lua/plugins/  # マシン間で共通化したい LazyVim の設定のみ
│   ├── .claude/               # ~/.claude/CLAUDE.md と rules/（全プロジェクト共通の指示）
│   ├── .local/bin/            # 自作コマンド（hiraku）
│   ├── .local/share/hiraku/   # hiraku のサーバー本体・画面
│   └── .latexmkrc             # 日本語 LaTeX 用の既定設定
├── packages/                  # L0: apt.txt / apt-office.txt / apt-tex.txt
├── scripts/
│   ├── texlive.sh             # root 権限なしで TeX Live を ~/.local/texlive に導入
│   ├── codex-agents.sh        # home/.claude/ から ~/.codex/AGENTS.md を生成
│   └── lib.sh                 # スクリプト共通関数
├── docker/
│   ├── working/               # 常駐開発コンテナ（apt + install.sh をイメージに組み込み）
│   └── debug/                 # sudo なしユーザーで install.sh を検証するコンテナ
├── docs/                      # 各ツール・トピック別の詳細ドキュメント
└── plans/                     # 設計・移行計画の記録
```

---

## 7. よくあるトラブルと対処法

### 既存の設定ファイルがある状態で `./install.sh` を実行したらどうなるか
既存のファイルは上書きせず、`~/.local/share/dotfiles/backup/<日時>/` へ元の相対パスを保ったまま自動で退避します。また、`post` ステップでは `~/.config/fish/` 配下（`functions` / `conf.d` / `completions`）にある管理外ファイルも同じ場所へ退避します。中身を確認して不要であれば、日時ディレクトリごと削除して問題ありません。

### ツール操作によってリポジトリ内のファイルに差分が出た・リンクが切れた
シンボリックリンク越しに設定ファイルへ書き込むツール（`git config --global`、`fisher install`、`gh config set` など）を実行すると、リポジトリ内の `home/` 配下が直接更新されます。`git status` で差分を確認し、取り込むか戻すかを判断してください。  
逆に、ファイルを消して作り直す挙動をするツールでは、シンボリックリンクが通常ファイルに置き換わることがあります。その場合は `./install.sh check` で「張られていない」と表示されるため、中身を確認してから `./install.sh link` でリンクを張り直してください。

### worktree から `./install.sh link` を実行するとエラーになる
仕様です。worktree から実行するとシンボリックリンクの参照先が worktree になり、worktree を削除した瞬間にすべての設定リンクが切れてしまいます。必ず本体のチェックアウトから実行してください。  
動作確認だけを行いたい場合は、仮のホームディレクトリを指定して実行します。
```bash
HOME=$(mktemp -d) ./install.sh --force link
```

### `git push` が `Authentication failed` で失敗する
そのマシンでまだ `gh auth login` を実行していません。`gh auth login` で認証を行ってください。  
また、既存リポジトリの remote URL が `git@github.com:`（SSH）のままになっている場合は、HTTPS に変更してください（手順は [docs/git/github-auth.md](docs/git/github-auth.md)）。

### `ssh <host> <command>`（非対話）で `mise` のツールが見つからない
Ubuntu の標準 `~/.bashrc` は非対話シェルの場合に先頭で終了するため、末尾に追記した設定まで到達しません。Docker 開発環境では `sshd` の `SetEnv` で補っていますが、それ以外の環境ではログインシェル経由で実行してください。
```bash
ssh <host> bash -lc '<command>'
```

### `claude update` や `herdr update` でツールを更新してよいか
使わないでください。これらのツールは `mise` でバージョンを管理しているため、自己更新を行うと `mise ls` の管理状態と実体が食い違ってしまいます（Claude Code の自動更新は `DISABLE_AUTOUPDATER=1` で無効化済みです）。更新時は `mise upgrade <tool> && ./install.sh tools`（全ツール一括なら短縮入力 `mu`）を使ってください。  
※ 例外として `agy`（Antigravity CLI）は `mise` 管理外のため、`agy` 自身の更新機能を使用します。

### Neovim（`~/.config/nvim`）を初期化・作り直したい
`~/.config/nvim` は dotfiles の管理対象外です（初回のみ LazyVim starter を配置します）。最初から作り直したい場合は、以下を実行してください。
```bash
rm -rf ~/.config/nvim ~/.local/share/nvim ~/.local/state/nvim ~/.cache/nvim
./install.sh link post
```

### 古い共有サーバーで一部のツールが起動しない（glibc バージョン不足）
31 ツールの大半は静的リンク版（musl）を使用しているため、古い環境でも動作します。一部、glibc に動的リンクしているツールの要求バージョンは以下のとおりです（2026-12 時点の実測）。

| ツール | 要求する glibc | 動作しない主な環境 |
| --- | --- | --- |
| `tree-sitter` | 2.39 | Ubuntu 22.04 以前・RHEL 9 以前（`nvim-treesitter` でパーサをビルド不可） |
| `node` | 2.28 | RHEL 7 / CentOS 7（LSP や npm 製ツールも影響） |
| `claude` | 2.26 | RHEL 7 / CentOS 7 |
| `nvim`（neovim-releases） / `uv` | 2.17 | ほぼなし |

`bat` / `fd` / `ripgrep` / `eza` / `yazi` は既定だと glibc 版が選ばれるため、`home/.config/mise/config.toml` で Linux（x64）向けに musl 版を明示指定しています。新しいツールを追加した際は `readelf -lW <バイナリ> | rg INTERP` で動的リンクかどうかを確認し、musl 版があればそちらを選択してください。

### 管理対象外のファイルについて
`~/.claude/settings.json` や auto memory など、ツール自身が頻繁に書き換えるファイルは意図的に管理対象外としています。

> Docker コンテナ固有のトラブルについては、[docker/debug/README.md の「よくあるエラーと対処」](docker/debug/README.md#よくあるエラーと対処) を参照してください。

---

## 8. 詳細ドキュメント一覧

すべてのドキュメントと目的別ガイドは [docs/README.md](docs/README.md) にまとめています。

| ドキュメント | 内容 |
| --- | --- |
| [docs/setup/ubuntu.md](docs/setup/ubuntu.md) | リモートの Ubuntu / 共有サーバーでのセットアップ手順と SSH agent forwarding |
| [docs/shell/fish-abbr.md](docs/shell/fish-abbr.md) | fish の補完の仕組みと短縮入力（abbreviation）一覧 |
| [docs/git/github-auth.md](docs/git/github-auth.md) | GitHub 認証（HTTPS + `gh`）と SSH 鍵の運用方針 |
| [docs/git/git-worktree.md](docs/git/git-worktree.md) | `ghq` + `gwq` + `herdr` を使った worktree 管理と並列エージェント運用 |
| [docs/terminal/herdr.md](docs/terminal/herdr.md) | herdr の使い方・キーバインド・設定反映フロー |
| [docs/editor/lazyvim.md](docs/editor/lazyvim.md) | Neovim + LazyVim の使い方・dotfiles との責務分担・プラグイン管理 |
| [docs/claude-code/claude-code.md](docs/claude-code/claude-code.md) | Claude Code の指示ファイル（`CLAUDE.md` / `rules/`）の階層と配布方法 |
| [docs/codex/codex.md](docs/codex/codex.md) | Codex CLI の導入・認証・`AGENTS.md` の共通化 |
| [docs/secrets/1password-direnv.md](docs/secrets/1password-direnv.md) | 1Password CLI + `direnv` による秘密情報管理 |
| [docs/cli/hiraku.md](docs/cli/hiraku.md) | リモートの Markdown / 画像 / 音声をローカルブラウザで見る `hiraku` の使い方 |
| [docs/cli/latexmk.md](docs/cli/latexmk.md) | 日本語 LaTeX（`platex` + `latexmk`）の構築と使い方 |
| [docker/working/README.md](docker/working/README.md) | 常駐開発用 Docker コンテナの使い方 |
| [docker/debug/README.md](docker/debug/README.md) | 検証用 Docker コンテナ（sudo なし環境）の使い方 |
| [docs/archive/nix/](docs/archive/nix/) | 旧 Nix 構成時代の資料（アーカイブ） |

---

## 参考

- mise: <https://mise.jdx.dev/>
- fisher: <https://github.com/jorgebucaran/fisher>
