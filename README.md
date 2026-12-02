# dotfiles

Linux（Ubuntu / Docker / **root 権限のない共有サーバー**）の開発環境を統一的に整えるための dotfiles です。

管理者権限（`sudo`）が必要なパッケージと、不要なツール・設定ファイルを分離して管理しているため、root 権限のない共有サーバーでもそのまま導入できます。

このリポジトリでは、**設定の追加・カスタマイズや日常の細かなメンテナンスは Coding Agent（Claude Code / Codex CLI / Antigravity CLI）に任せる前提**としています。この README には、人間が実際に行う**環境構築・認証・日々の開発ワークフローとライフサイクル**をまとめています。

> - **Coding Agent 向けの編集・運用ガイド**: [CLAUDE.md](CLAUDE.md)（どこに何を追加するか・変更種別ごとの反映コマンド・検証手順）
> - **詳細ドキュメント**: 各ツールの使い方や個別ガイドは [docs/](docs/README.md) にまとめています。

---

## 目次

1. [主な機能・含まれるツール](#1-主な機能含まれるツール)
2. [初回セットアップ](#2-初回セットアップ)
3. [セットアップ後の設定（任意）](#3-セットアップ後の設定任意)
4. [日々の作業とライフサイクル](#4-日々の作業とライフサイクル)
5. [仕組みとディレクトリ構成](#5-仕組みとディレクトリ構成)
6. [よくあるトラブルと対処法](#6-よくあるトラブルと対処法)
7. [詳細ドキュメント一覧](#7-詳細ドキュメント一覧)

---

## 1. 主な機能・含まれるツール

| カテゴリ | 内容 | 詳細 |
| --- | --- | --- |
| シェル | 対話 bash から fish へ自動切り替え。fisher によるプラグイン管理（autopair / sponge / fzf.fish / **pure** プロンプト）、git・1Password・dotfiles 用の短縮入力（abbreviation） | [fish の補完と短縮入力](docs/shell/fish-abbr.md) |
| Git / GitHub | `pull.rebase` と `push.autoSetupRemote` を既定で有効化。GitHub との通信は HTTPS + `gh` CLI の認証を使用（コミット署名は行わない） | [GitHub 認証の方針](docs/git/github-auth.md) |
| リポジトリ / worktree 管理 | `ghq` + `gwq` で clone も worktree も `~/ghq` 配下に集約。`dev` でリポジトリ間をあいまい検索移動、`gwq add` / `gwq cd` で同一リポジトリの worktree 間を移動 | [git worktree 運用ガイド](docs/git/git-worktree.md) |
| ターミナル | 手元の **[herdr app](https://herdr.dev/)**（GUI）から接続する前提。リモート側で動く `herdr-core` の設定（fish 起動設定）のみを配布（TUI 版 `herdr` やローカル端末の設定は対象外） | [herdr app（herdr-core）の設定](docs/terminal/herdr.md) |
| エディタ | Neovim + [LazyVim](https://www.lazyvim.org/)。初回セットアップ時に starter を自動配置し、以降はユーザー側で自由にカスタマイズ可能 | [Neovim + LazyVim ガイド](docs/editor/lazyvim.md) |
| CLI ツール | `bat` / `eza` / `fzf` / `zoxide` / `direnv` / `gh` / `op`（1Password） / `lazygit` / `ripgrep` / `fd` / `jq` / `yq` / `yazi` / `btop` / `uv` など | [`home/.config/mise/config.toml`](home/.config/mise/config.toml) |
| 秘密情報管理 | 1Password CLI（`op`）+ `direnv` の `use op`。平文の `.env` をディスクに置かず、`op://...` 参照のみをリポジトリで管理 | [1Password + direnv ガイド](docs/secrets/1password-direnv.md) |
| AI コーディングエージェント | Claude Code・Codex CLI・Antigravity CLI（`agy`）。全プロジェクト共通の指示を `home/.claude/` で一元管理し、Claude Code と Codex の両方に配布 | [Claude Code](docs/claude-code/claude-code.md) / [Codex CLI](docs/codex/codex.md) |
| 文書確認（任意） | LibreOffice と日本語フォントによる pptx / docx の表示確認 | [`packages/apt-office.txt`](packages/apt-office.txt) |

---

## 2. 初回セットアップ

### 前提条件

- Linux 環境（Ubuntu / Debian 系、または共有サーバー）
- `git` と `curl` が利用できること
  - `perl` があると Codex 用指示ファイルの生成も行えます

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
| 1. システムパッケージ | `system` | `packages/apt*.txt` の不足パッケージをグループ（`base` / `office`）ごとに表示し、`sudo apt-get` で導入するか確認 | `n` |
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

---

## 4. 日々の作業とライフサイクル

普段の開発で人間が実際に行う操作と、環境全体のライフサイクルをまとめています。  
設定ファイルの追加・変更やツールの追加といったカスタマイズ作業自体は Coding Agent に依頼する前提のため、編集手順の詳細は [CLAUDE.md](CLAUDE.md) に集約しています。

### 4-1. リポジトリの取得と移動（`ghq` / `dev` / `gwq`）

この環境では、リポジトリの clone（本体）も作業用の worktree も、すべて `~/ghq` 配下に並べて管理します。

```text
~/ghq/
  github.com/<owner>/<repo>              ← リポジトリ本体（ghq get で配置）
  github.com/<owner>/<repo>=<branch>     ← worktree（gwq add などで本体の隣に配置）
```

そのため、プロジェクト間の移動も worktree 間の移動も同じ感覚で行えます。

```fish
# 新しいリポジトリを ~/ghq 配下に clone する
ghq get <owner>/<repo>

# リポジトリ・worktree をあいまい検索して移動する（fzf が開きます）
dev

# キーワードで絞り込んで移動する（候補が 1 件なら即移動）
dev dotfiles

# 現在のリポジトリで worktree を作って移動する / 別 worktree へ移動する
gwq add -b <branch>
gwq cd
```

worktree の詳しい運用方法や片付け手順は [docs/git/git-worktree.md](docs/git/git-worktree.md) を参照してください。

### 4-2. 開発と Coding Agent 運用のライフサイクル

日々の開発は、**人間が本体のチェックアウト（`main`）で指示・レビューを行い、実作業は Coding Agent に任せる**サイクルで回します。

1. **接続・移動**: 手元の herdr app（GUI）から開発マシンへ接続し、`dev` で対象リポジトリの本体へ移動します。
2. **秘密情報の解放（必要なプロジェクトのみ）**: 1Password を使うリポジトリでは `opsi` でサインインします（初回のみ `direnv allow` を実行します）。
3. **エージェントへ依頼**: Claude Code（`claude`）/ Codex CLI（`codex`）/ Antigravity CLI（`agy`）を起動し、実装や調査を依頼します。ファイルを編集する作業はエージェントが worktree とブランチを切って進めます。
4. **確認・マージ**: 変更内容を確認し、PR をマージします（コミットからマージまでエージェントに任せることもできます）。
5. **最新化**: 本体のチェックアウトで `git pull`（短縮入力 `gpl`）し、次の作業へ移ります。

### 4-3. dotfiles の変更反映と複数マシン間のライフサイクル

dotfiles 自体の設定変更やツール追加も Coding Agent に依頼して構いません。ただし、**実環境（`~/`）への `./install.sh` の適用とツール更新だけは、安全のため人間が実行する**ルールにしています（エージェントは仮の `HOME` で検証するのみです）。

```text
[1. エージェントへ依頼] ─→ [2. PR マージ] ─→ [3. 本体で git pull] ─→ [4. 必要時のみ反映コマンド]
                                                                              │
                                             別マシンでも 3〜4 を実行 ────────┘
```

1. **変更の依頼とマージ**: Coding Agent に設定追加・ツール変更を依頼し、PR をマージします。
2. **本体の更新**: `dev dotfiles` で本体へ移動し、`git pull`（`gpl`）で取り込みます。
3. **変更に応じた反映（必要なときだけ）**: エージェントがマージ後に実行すべきコマンドを案内します。
   - **既存の設定ファイルを編集しただけ** → 操作不要（シンボリックリンク越しに即反映。シェルや対象ツールを再起動してください）
   - **ファイルの追加・削除や `user.env` の変更** → `dfi link`
   - **CLI ツールの追加・変更** → `dfi tools`
   - **fish プラグインや Codex 向け指示（`AGENTS.md`）の更新** → `dfi post`
   - **システムパッケージの追加（`sudo` あり環境のみ）** → `dfi system`
4. **定期メンテナンス・別マシンへの同期**:
   - ツールのバージョンを一括更新したいときは `mu`（`mise upgrade` + `./install.sh tools`）を実行します。
   - 別のマシンや共有サーバーも同じ状態に揃えたいときは、そのマシンで `dev dotfiles` → `git pull` し、まとめて反映したい場合は `dfi`（対話形式）または該当サブコマンドを実行します。
   - 環境の状態や不足を確認したいときは `dfc`（`./install.sh check`）を実行します。

### 4-4. よく使うコマンド一覧

人間が普段ターミナルでよく入力するコマンド・fish 短縮入力です（短縮入力の全一覧は `abbr --show` または [docs/shell/fish-abbr.md](docs/shell/fish-abbr.md)）。

| 用途 | コマンド | 説明 |
| --- | --- | --- |
| リポジトリ移動 | `dev` / `dev <keyword>` | `~/ghq` 配下のリポジトリ・worktree を fzf で検索して移動 |
| リポジトリ取得 | `ghq get <owner>/<repo>` | `~/ghq` の標準レイアウトで clone |
| worktree 作成 / 移動 | `gwq add -b <branch>` / `gwq cd` | 本体の隣に worktree を作成して移動 / 既存 worktree へ移動 |
| dotfiles の反映 | `dfi` / `dfi link` / `dfi tools` / `dfi post` | `$DOTFILES_DIR/install.sh` の短縮入力 |
| 環境の状態確認 | `dfc` | `$DOTFILES_DIR/install.sh check`（変更なしで不足・リンク切れを確認） |
| ツールの一括更新 | `mu` | `mise upgrade` 実行後、`~/.local/bin` のリンクを張り直し |
| 1Password サインイン | `opsi` | `op signin \| source`（`direnv` の `use op` を有効化） |
| Git TUI | `lg` | `lazygit` を起動 |
| 短縮入力の確認 | `abbr --show` | 登録されている fish の短縮入力を一覧表示 |

---

## 5. 仕組みとディレクトリ構成

### 3 つの管理方式

このリポジトリは、次の 3 つの仕組みを組み合わせて環境を構築します。

1. **mise（CLI ツール管理・root 不要）**  
   ビルド済みバイナリを導入し、実体を `~/.local/bin` へシンボリックリンクします。`mise` はインストール・更新時のみ動作し、普段のコマンド実行時には経由しません（実行時オーバーヘッドを避けるため、shims や `mise activate` は使用していません）。
2. **ファイル単位のシンボリックリンク（設定管理・root 不要）**  
   `home/` 以下のファイルを `~/` の同じ相対パスへファイル単位でリンクします。
3. **apt パッケージ一覧（システム基盤・root 必要）**  
   コンパイラやロケールなど管理者権限が必要なパッケージだけを `packages/apt*.txt` に分離しています。

> **移行の経緯**: 以前は Nix Flakes + Home Manager で管理していましたが、root 権限のない共有サーバーで使えない点や Docker での `nix-daemon` 管理の負担から、現在の構成へ移行しました。経緯と比較の詳細は [docs/archive/nix/nixless-mise-symlink-redesign.md](docs/archive/nix/nixless-mise-symlink-redesign.md) を参照してください。

### 4 つの層（L0〜L3）の役割分担

| 層 | 内容 | root 権限 | 管理場所 / 実行コマンド |
| --- | --- | --- | --- |
| **L0: システム** | `git`・コンパイラ・ロケール・`python3`・LibreOffice・日本語フォント | **必要** | `packages/apt*.txt` → `./install.sh system` |
| **L1: ツール** | `fish` / `neovim` / `claude` / `codex` / `agy` などの CLI 全般 | 不要 | `home/.config/mise/config.toml` → `./install.sh tools` |
| **L2: 設定** | fish / git / `herdr-core` / Claude Code 共通指示などの設定ファイル | 不要 | `home/` → `./install.sh link` |
| **L3: 生成物** | Git の個人設定・Codex の `AGENTS.md`・fish プラグイン・`gwq` の fish 統合 | 不要 | `./install.sh link` / `./install.sh post` |

root 権限のない環境では L0 をスキップして L1〜L3 だけを導入します。L0 に依存する一部機能（LibreOffice による pptx 確認など）はその環境では利用できませんが、その他のツールやシェル環境は問題なく動作します。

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
│   │   ├── git/ gh/ bat/ direnv/ gwq/ herdr-core/ fontconfig/
│   │   └── nvim/lua/plugins/  # マシン間で共通化したい LazyVim の設定のみ
│   └── .claude/               # ~/.claude/CLAUDE.md と rules/（全プロジェクト共通の指示）
├── packages/                  # L0: apt.txt / apt-office.txt
├── scripts/
│   ├── codex-agents.sh        # home/.claude/ から ~/.codex/AGENTS.md を生成
│   └── lib.sh                 # スクリプト共通関数
├── docker/
│   ├── working/               # 常駐開発コンテナ（apt + install.sh をイメージに組み込み）
│   └── debug/                 # sudo なしユーザーで install.sh を検証するコンテナ
└── docs/                      # 各ツール・トピック別の詳細ドキュメント
```

---

## 6. よくあるトラブルと対処法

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

### `claude update` や `codex update` でツールを更新してよいか
使わないでください。これらのツールは `mise` でバージョンを管理しているため、自己更新を行うと `mise ls` の管理状態と実体が食い違ってしまいます（Claude Code の自動更新は `DISABLE_AUTOUPDATER=1` で無効化済みです）。更新時は `mise upgrade <tool> && ./install.sh tools`（全ツール一括なら短縮入力 `mu`）を使ってください。  
※ 例外として `agy`（Antigravity CLI）は `mise` 管理外のため、`agy` 自身の更新機能を使用します。

### Neovim（`~/.config/nvim`）を初期化・作り直したい
`~/.config/nvim` は dotfiles の管理対象外です（初回のみ LazyVim starter を配置します）。最初から作り直したい場合は、以下を実行してください。
```bash
rm -rf ~/.config/nvim ~/.local/share/nvim ~/.local/state/nvim ~/.cache/nvim
./install.sh link post
```

### 古い共有サーバーで一部のツールが起動しない（glibc バージョン不足）
導入するツールの大半は静的リンク版（musl）を使用しているため、古い環境でも動作します。一部、glibc に動的リンクしているツールの要求バージョンは以下のとおりです（2026-12 時点の実測）。

| ツール | 要求する glibc | 動作しない主な環境 |
| --- | --- | --- |
| `tree-sitter` | 2.39 | Ubuntu 22.04 以前・RHEL 9 以前（`nvim-treesitter` でパーサをビルド不可） |
| `node` | 2.28 | RHEL 7 / CentOS 7（LSP や npm 製ツールも影響） |
| `claude` | 2.26 | RHEL 7 / CentOS 7 |
| `nvim`（neovim-releases） / `uv` | 2.17 | ほぼなし |

`bat` / `fd` / `ripgrep` / `eza` / `yazi` は既定だと glibc 版が選ばれるため、`home/.config/mise/config.toml` で Linux（x64）向けに musl 版を明示指定しており、古い環境でも動作します。

### 管理対象外のファイルについて
`~/.claude/settings.json` や auto memory など、ツール自身が頻繁に書き換えるファイルは意図的に管理対象外としています。

> Docker コンテナ固有のトラブルについては、[docker/debug/README.md の「よくあるエラーと対処」](docker/debug/README.md#よくあるエラーと対処) を参照してください。

---

## 7. 詳細ドキュメント一覧

すべてのドキュメントと目的別ガイドは [docs/README.md](docs/README.md) にまとめています。Coding Agent 向けのリポジトリ構成・カスタマイズ・運用ルールは [CLAUDE.md](CLAUDE.md) を参照してください。

| ドキュメント | 内容 |
| --- | --- |
| [docs/setup/ubuntu.md](docs/setup/ubuntu.md) | リモートの Ubuntu / 共有サーバーでのセットアップ手順と SSH agent forwarding |
| [docs/shell/fish-abbr.md](docs/shell/fish-abbr.md) | fish の補完の仕組みと短縮入力（abbreviation）一覧 |
| [docs/git/github-auth.md](docs/git/github-auth.md) | GitHub 認証（HTTPS + `gh`）と SSH 鍵の運用方針 |
| [docs/git/git-worktree.md](docs/git/git-worktree.md) | `ghq` + `gwq` を使った worktree 管理と並列エージェント運用 |
| [docs/terminal/herdr.md](docs/terminal/herdr.md) | herdr app（`herdr-core`）のリモート側設定と反映方法 |
| [docs/editor/lazyvim.md](docs/editor/lazyvim.md) | Neovim + LazyVim の使い方・dotfiles との責務分担・プラグイン管理 |
| [docs/claude-code/claude-code.md](docs/claude-code/claude-code.md) | Claude Code の指示ファイル（`CLAUDE.md` / `rules/`）の階層と配布方法 |
| [docs/codex/codex.md](docs/codex/codex.md) | Codex CLI の導入・認証・`AGENTS.md` の共通化 |
| [docs/secrets/1password-direnv.md](docs/secrets/1password-direnv.md) | 1Password CLI + `direnv` による秘密情報管理 |
| [docker/working/README.md](docker/working/README.md) | 常駐開発用 Docker コンテナの使い方 |
| [docker/debug/README.md](docker/debug/README.md) | 検証用 Docker コンテナ（sudo なし環境）の使い方 |
| [docs/archive/nix/](docs/archive/nix/) | 旧 Nix 構成時代の資料（アーカイブ） |

---

## 参考

- mise: <https://mise.jdx.dev/>
- fisher: <https://github.com/jorgebucaran/fisher>
