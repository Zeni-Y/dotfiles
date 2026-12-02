# dotfiles

Linux (Ubuntu / Docker / **root の無い共有サーバー**) のホームディレクトリを、
**root が要るもの・要らないものに分けて**揃える dotfiles です。

以前は Nix Flakes + Home Manager で管理していましたが、root の無い共有サーバーで使えないこと、
Docker で nix-daemon の世話が要ることから、Nix をやめて次の 3 つに置き換えました
(経緯と比較は [plans/nixless-mise-symlink-redesign.md](plans/nixless-mise-symlink-redesign.md))。

- **mise** — CLI ツールをビルド済みバイナリで入れ、実体を `~/.local/bin` に symlink する (root 不要)。
  mise は入れるときだけ動き、コマンドの実行時には挟まらない (shims / `mise activate` は使わない)
- **symlink** — `home/` 以下を `~/` の同じ相対パスへファイル単位で張る (root 不要)
- **apt の一覧** — root が要るものだけ。root がある環境で人間が入れる

> **補足資料は [docs/](docs/) にまとめています。**
>
> | ドキュメント | 内容 |
> | --- | --- |
> | [docs/setup/ubuntu.md](docs/setup/ubuntu.md) | リモートの Ubuntu / 共有サーバーでのセットアップ手順 |
> | [docs/terminal/herdr.md](docs/terminal/herdr.md) | herdr の使い方 (タブ / ペイン / workspace)・キーバインド・設定の反映フロー |
> | [docs/editor/lazyvim.md](docs/editor/lazyvim.md) | Neovim + LazyVim の使い方・dotfiles との責務分担・プラグインのライフサイクル |
> | [docs/claude-code/claude-code.md](docs/claude-code/claude-code.md) | Claude Code の指示ファイル (CLAUDE.md / rules) の階層と配り方 |
> | [docs/codex/codex.md](docs/codex/codex.md) | Codex CLI (OpenAI) の導入・認証・AGENTS.md を Claude Code と共通化する配り方 |
> | [docs/secrets/1password-direnv.md](docs/secrets/1password-direnv.md) | API キー / トークン / .env を 1Password + direnv で管理する |
> | [docs/archive/nix/](docs/archive/nix/) | Nix 時代の資料 (Nix の概念・fish と Nix の PATH)。再検討するとき用 |

---

## 目次

1. [何ができるか](#何ができるか)
2. [層の分け方](#層の分け方)
3. [ディレクトリ構成](#ディレクトリ構成)
4. [初回セットアップ](#初回セットアップ)
5. [日々の運用](#日々の運用)
6. [どこに何を足すか](#どこに何を足すか)
7. [既知のハマりどころ](#既知のハマりどころ)

---

## 何ができるか

| トピック | 中身 |
| --- | --- |
| シェル | bash → fish への自動切替・fish プラグイン (autopair / sponge / fzf.fish / **pure** プロンプト、fisher で管理)・git / herdr / dotfiles の短縮入力 ([abbreviation](docs/shell/fish-abbr.md)) |
| Git | rebase 既定・push.autoSetupRemote・GitHub とは https で通信し認証は gh の credential helper・コミット署名はしない ([docs/git/github-auth.md](docs/git/github-auth.md)) |
| ターミナル | [herdr](https://herdr.dev/) (prefix `C-q`, セッション永続化, Catppuccin)。手元のターミナルの設定は対象外 |
| エディタ | Neovim + [LazyVim](https://www.lazyvim.org/) (初回に starter を取得・`~/.config/nvim` はユーザ管理) |
| CLI ツール | bat / eza / fzf / zoxide / direnv / gh / op (1Password) / lazygit / ripgrep / fd / jq / yq / yazi / btop / uv |
| リポジトリ / worktree | ghq + gwq — clone も worktree も `~/ghq` に集約。`dev` で fzf 移動、`gwq add` / `gwq cd` は現在のシェルごと移動する ([docs/git/git-worktree.md](docs/git/git-worktree.md)) |
| 秘密情報 | 1Password CLI (`op`) + direnv の `use op` — `.env` を平文で置かず、リポジトリには `op://…` の参照だけを置く ([docs/secrets/1password-direnv.md](docs/secrets/1password-direnv.md)) |
| コーディングエージェント | Claude Code・Codex CLI・Antigravity CLI (`agy`。`install.sh tools` が Google の配布サーバーから入れる)。Claude Code と Codex には全プロジェクト共通の指示を **同じ内容で配る** (`~/.claude/CLAUDE.md` + `~/.claude/rules/` / `~/.codex/AGENTS.md`) ([docs/claude-code/claude-code.md](docs/claude-code/claude-code.md), [docs/codex/codex.md](docs/codex/codex.md)) |
| 文書 | `hiraku` (リモートのファイルを手元のブラウザで見る)・日本語 LaTeX (latexmk)・LibreOffice での pptx 確認 |

---

## 層の分け方

| 層 | 中身 | root | 置き場所 / 入れ方 |
| --- | --- | --- | --- |
| L0 システム | git・コンパイラ・ロケール・python3・LibreOffice・日本語フォント | **要る** | `packages/apt*.txt` → `./install.sh system` (sudo を使う。聞かれて y のときだけ入れる) |
| L1 ツール | fish / neovim / herdr / claude / codex / agy など CLI 全般 | 要らない | `home/.config/mise/config.toml` → `./install.sh tools` (mise install + `~/.local/bin` へ symlink) |
| L2 設定 | fish / git / herdr / Claude の指示ファイルなど | 要らない | `home/` → `./install.sh link` (symlink) |
| L3 生成物 | git の個人情報・Codex の AGENTS.md・fish プラグイン・gwq の fish 統合 | 要らない | `./install.sh link` / `./install.sh post` |

`./install.sh` を引数無しで実行すると、L0 → L2 → L1 → L3 の順に**何をするかを見せて確認しながら**進む。
**root の無い共有サーバーでは L0 の質問に n と答えて、L1〜L3 だけを入れる。** 欠けたもの (L0) は最後の確認が
一覧で出す。L0 に依存する機能 (LibreOffice での確認など) はその環境では使えないものとして諦める。
TeX Live だけは root 無しでも入れられるので `scripts/texlive.sh` を用意している。

| 環境 | 実行するもの |
| --- | --- |
| Ubuntu (sudo あり) | `./install.sh` (L0 の質問に y) |
| 共有サーバー (root 無し) | `./install.sh` (L0 は管理者が入れたものを使う) |
| Docker ([docker/working](docker/working/README.md)) | Dockerfile が apt を入れ、`./install.sh` を確認無しで流す (端末が無いと L0 を飛ばして通す) |

---

## ディレクトリ構成

```
.
├── install.sh                 # 入口。root 不要・何度実行してもよい
├── user.env                   # 個人情報 (git のコミッタ名・メール・GitHub の owner 名)
├── home/                      # ~/ にそのまま symlink するファイル
│   ├── .config/
│   │   ├── mise/config.toml   # L1 のツール一覧
│   │   ├── fish/              # config.fish / conf.d / functions / fish_plugins
│   │   ├── dotfiles/          # bashrc (~/.bashrc から 1 行で読む)
│   │   ├── git/ gh/ bat/ direnv/ gwq/ herdr/ herdr-core/ fontconfig/
│   │   └── nvim/lua/plugins/  # マシン間で揃えたい LazyVim の spec だけ
│   ├── .claude/               # ~/.claude/CLAUDE.md と rules/ (全プロジェクト共通の指示)
│   ├── .local/bin/            # 自作コマンド (hiraku)
│   ├── .local/share/hiraku/   # hiraku の画面
│   └── .latexmkrc
├── packages/                  # L0: apt.txt / apt-office.txt / apt-tex.txt
├── scripts/
│   ├── texlive.sh             # root 無しで TeX Live を ~/.local/texlive に入れる
│   ├── codex-agents.sh        # ~/.codex/AGENTS.md を home/.claude/ から生成
│   └── lib.sh
├── docker/
│   ├── working/               # 常駐開発コンテナ (apt + install.sh を焼き込む)
│   └── debug/                 # sudo の無いユーザーで install.sh を試す箱
├── docs/                      # 補足資料
└── plans/                     # 実装前に書いた計画 (履歴として残す)
```

---

## 初回セットアップ

```bash
# 1. clone (本体のチェックアウトに置く。worktree から install.sh を実行すると拒否される)
git clone https://github.com/Zeni-Y/dotfiles.git ~/ghq/github.com/Zeni-Y/dotfiles
cd ~/ghq/github.com/Zeni-Y/dotfiles

# 2. 個人情報を書き換える (自分のフォークなら)
$EDITOR user.env

# 3. 対話式で入れる。段階ごとに何をするかが出るので、y / n で答えて進む
./install.sh

# 4. 新しいシェルを開く (bash から fish に切り替わる)
exec bash
```

`./install.sh` は次の順に進む (確認無しで通すなら `./install.sh -y`。そのとき 1 は飛ばす)。

| 段階 | やること | 既定 |
| --- | --- | --- |
| 1. システムパッケージ | `packages/apt*.txt` の不足を表示し、グループ (base / office / tex) ごとに sudo apt で入れるか聞く | n |
| 2. 設定ファイル | `home/` を `~/` に symlink・`~/.bashrc` に 1 行・`user.env` から git の個人情報 | Y |
| 3. CLI ツール | mise を入れてツールを入れる。終わったら GitHub にログインするか聞く | Y |
| 4. fish プラグインなど | fisher・gwq の fish 統合・LazyVim starter・`~/.codex/AGENTS.md` | Y |
| (最後) 確認 | 足りないものと、張られていない symlink を表示する | — |

- 公開リポジトリなので clone に認証は要らない。push するマシンでは GitHub へのログインが要る
  (3 の後に聞かれる。→ [docs/git/github-auth.md](docs/git/github-auth.md))。
- 3 では mise がツールの版を GitHub API で引く。未認証だと 1 時間 60 回までで、
  初回に足りなくなることがある。そのとき 3 の後でログインすると、落ちたツールを入れ直す。
  `gh` にログイン済みなら最初からその token を使う。
- mise 本体は `install.sh` に書いた版を GitHub Releases から取り、`SHASUMS256.txt` と照合して
  `~/.local/bin/mise` に置く (`curl | sh` はしない)。
- 段階は名前で個別にも呼べる (`./install.sh link` など。段階の確認はしない)。日々の運用は下の表。

> **未確認**: `system` / `link` / `check` と対話の流れは仮の HOME で動かして確かめた。
> `tools` (mise によるツールの導入)、`post`、Docker イメージのビルドは、対話式にしてからは試していない。

---

## 日々の運用

| やりたいこと | コマンド (fish の abbr) |
| --- | --- |
| 設定ファイルを直す | リポジトリ側を編集するだけ。symlink なので**即反映** (新しいシェル / ツールの再起動) |
| `home/` にファイルを足した・消した | `./install.sh link` (`dfi link`)。`dfi` だけなら対話式で全部 |
| ツールを足した (`config.toml`) | `./install.sh tools` か `mise install` |
| ツールを更新する | `mise upgrade` → `./install.sh tools` (`mu` が両方やる)・確認は `mise outdated` (`mo`) |
| mise 本体を更新する | `mise self-update` |
| `user.env` を直した | `./install.sh link` |
| 状態を確かめる | `./install.sh check` (`dfc`) |
| root が要るものを足した (`packages/`) | `./install.sh system` |
| 設定を戻す | `git log` / `git revert` (世代のロールバックは無い) |

---

## どこに何を足すか

| 種類 | 置き場所 |
| --- | --- |
| root 無しで入る CLI ツール | `home/.config/mise/config.toml` |
| root が要るもの | `packages/apt.txt` (任意のものは `apt-<group>.txt` を置くとグループになる。説明は `install.sh` の `GROUP_DESC`) |
| ツールの設定ファイル | `home/.config/<tool>/...` (置いて `./install.sh link`) |
| fish の環境変数・PATH | `home/.config/fish/conf.d/00-dotfiles.fish` (bash 側は `home/.config/dotfiles/bashrc`) |
| fish の短縮入力 | `home/.config/fish/conf.d/abbr.fish` |
| fish の関数 | `home/.config/fish/functions/<name>.fish` |
| fish プラグイン | `home/.config/fish/fish_plugins` → `fisher update` |
| 個人情報 | `user.env` |
| 全プロジェクト共通の Claude / Codex の指示 | `home/.claude/` |

**ファイル単位で symlink する**のが唯一の規則。`~/.config/fish/` や `~/.claude/` には
ツール自身が書くファイル (`fish_variables` / `settings.json` / `projects/`) が同居するので、
ディレクトリごとリポジトリに向けない。

---

## 既知のハマりどころ

- **ツールが symlink 越しにリポジトリを書き換えることがある。** `git config --global` (`~/.gitconfig` が無いとき)、
  `fisher install`、`gh config set` などは `home/` のファイルを直接書き換える。`git status` に差分が出たら
  残すか戻すかを決める。逆に、ツールが「消して作り直す」書き方をすると symlink が実ファイルに置き換わる。
  `./install.sh check` が「張られていない」と出すので、中身を確かめて `./install.sh link` で張り直す。
- **既に実ファイルがある場所には、退避してから symlink を張る。** 退避先は
  `~/.local/share/dotfiles/backup/<日時>/` (元の相対パスのまま)。`~/.config/fish/` の functions / conf.d /
  completions にある管理外のファイル (古いプラグインのコピーなど) も `post` が同じ場所に退避する。
  中身を確かめたら日時のディレクトリごと消してよい。
- **worktree から `./install.sh link` / `env` は実行できない。** symlink の先が worktree になり、
  worktree を消した瞬間に全部切れるため。試すだけなら `HOME=$(mktemp -d) ./install.sh --force link`。
- **`ssh <host> <command>` (非対話) では mise のツールが PATH に無い。** Ubuntu の `~/.bashrc` は
  非対話なら先頭で return するので、末尾に足した 1 行まで届かない。Docker では sshd の `SetEnv` で足している。
  それ以外は `ssh <host> bash -lc '<command>'` にする。
- **`~/.config/nvim` は dotfiles 管理外。** 初回だけ LazyVim starter を取得し、以降は触らない。
  作り直したいときは `rm -rf ~/.config/nvim ~/.local/share/nvim ~/.local/state/nvim` → `./install.sh link post`。
- **push が `Authentication failed` になる。** そのマシンでまだ `gh auth login` していない。
  remote が `git@github.com:` のままのリポジトリは ssh-agent が要るので、https に直す
  (→ [docs/git/github-auth.md](docs/git/github-auth.md))。
- **`claude update` / `herdr update` などの自己更新は使わない。** バージョンは mise が持っているので、
  入れ替わると `mise ls` と実体がずれる。Claude Code の自動更新は `DISABLE_AUTOUPDATER=1` で止めている。
  更新は `mise upgrade <tool>` の後に `./install.sh tools` (abbr の `mu` は全ツールでこの 2 つをまとめて実行)。
  例外は `agy` で、mise の管理外 (`install.sh tools` が無いときだけ入れる) なので更新は agy 自身に任せる。
- **共有サーバーの glibc が古いと、一部のツールが動かない。** 31 ツールの大半は静的リンク (musl) を選んでいて
  どこでも動く。glibc に動的リンクしているものと、要求する glibc の版 (2026-12 時点の実測):

  | ツール | 要求する glibc | 動かない例 |
  | --- | --- | --- |
  | tree-sitter | 2.39 | Ubuntu 22.04 以前・RHEL 9 以前 (nvim-treesitter がパーサをビルドできない) |
  | node | 2.28 | RHEL 7 / CentOS 7 (LSP と npm のツールも道連れ) |
  | claude | 2.26 | RHEL 7 / CentOS 7 |
  | nvim (neovim-releases) / uv | 2.17 | ほぼ無い |

  bat / fd / ripgrep / eza / yazi は既定だと glibc 版 (bat は 2.39) が選ばれるので、
  `home/.config/mise/config.toml` で Linux だけ musl 版を指定している。ツールを足したら
  `readelf -lW <バイナリ> | rg INTERP` で動的リンクかを確かめ、musl 版があればそちらを選ぶ。
- **`~/.claude/settings.json` と auto memory は管理外。** Claude Code 自身が書くファイル。

Docker コンテナ固有のトラブルは
[docker/debug/README.md の「よくあるエラーと対処」](docker/debug/README.md#よくあるエラーと対処) を参照。

---

## 参考

- mise: <https://mise.jdx.dev/>
- fisher: <https://github.com/jorgebucaran/fisher>
