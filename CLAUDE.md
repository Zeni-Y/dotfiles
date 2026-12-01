# CLAUDE.md

`dotfiles` — Linux (Ubuntu / WSL2 / Docker / root の無い共有サーバー) と macOS (Apple Silicon) の
ホームディレクトリを揃える dotfiles。以前は Nix + Home Manager 版の `dotfiles-nix` だった (2026-12 に改名)。
root が要るもの (apt / Homebrew の一覧) と要らないもの (mise のツール・`home/` の symlink) を分け、
その環境で入るものだけ入れる。CI もテストも無い。設計は `plans/nixless-mise-symlink-redesign.md`。

worktree・ブランチ・コミット・PR の作法は全プロジェクト共通なので `~/.claude/CLAUDE.md` と
`~/.claude/rules/` にある (**このリポジトリの `home/.claude/` がその配布元**)。
ここには dotfiles 固有のことだけを書く。

## 絶対に守ること

- **本体のチェックアウトで `./install.sh` を実行しない。** `~/` 全体に効くので、適用は人間が行う。
  エージェント側の検証は仮の HOME で行う (worktree からは `--force` が要る):
  ```bash
  S=$(mktemp -d); HOME=$S ./install.sh --force link rc env check
  shellcheck -x install.sh scripts/*.sh home/.local/bin/*
  for f in home/.config/fish/**/*.fish home/.config/fish/config.fish; do fish -n $f; end
  ```
- **`scripts/system.sh --apply` を実行しない** (sudo を使う)。`--apply` 無しで不足を表示するだけなら可。
- **`home/` の下は `~/` に symlink される。** ここに置いたファイルはそのまま全マシンの `~/` に現れる。
  秘密情報や、ツール自身が書き換えるファイル (`~/.claude/settings.json` など) を置かない。
- **`ref/` を編集しない。** 他人の dotfiles のクローン (gitignore 済み)。読むのは自由。

## スコープ (勝手に広げない)

- 対象は **Linux と macOS (Apple Silicon)**。どちらも `~/` だけを扱う。
- **root が無い環境を第一級に扱う。** L1〜L3 (`./install.sh`) は root 無しで完結させる。
  root が要るものは `packages/` に足し、無い環境では `./install.sh check` が欠けを報告するだけにする。
- 一度設計から外したもの (Nix / Home Manager / nix-darwin / nix-portable / chezmoi / tmux / zellij / Zed) を
  再導入する提案はしない。

## どこに何があるか

| パス | 役割 |
| --- | --- |
| `install.sh` | 入口 (link / rc / env / tools / post / check) |
| `user.env` | 個人情報 (git のコミッタ名・メール・GitHub owner・WSL の Windows ユーザー名) |
| `home/` | `~/` に同じ相対パスで symlink するファイル |
| `home/.config/mise/config.toml` | L1: root 無しで入れる CLI ツールの一覧 |
| `home/.config/fish/` | fish の設定。PATH は `conf.d/00-dotfiles.fish`、abbr は `conf.d/abbr.fish` |
| `home/.config/dotfiles/` | bash / zsh の設定 (`~/.bashrc` 等の末尾から 1 行で読む) |
| `home/.claude/` | **`~/.claude/CLAUDE.md` と `~/.claude/rules/` の配布元** |
| `packages/` | L0: root が要るもの (`apt*.txt` / `Brewfile`) |
| `scripts/` | `system.sh` (L0) / `texlive.sh` / `codex-agents.sh` (`~/.codex/AGENTS.md` を生成) |
| `docker/` | `working` (常駐開発) / `debug` (sudo の無いユーザーで試す箱) |
| `docs/` | 補足資料。足したら README と `docs/README.md` の索引にも行を足す |
| `plans/` | 実装前に書いた計画。作業後も消さない |
| `ref/` | 他人の dotfiles (gitignore 済み・参照専用) |

置き場所に迷ったら: **root 無しで入るツールは mise、設定ファイルは `home/` の該当パス、
root が要るものは `packages/`**。

## 意図的にそうしているもの (「きれいにする」提案をしない)

- **symlink はファイル単位。** ディレクトリごとにすると、ツールが同じディレクトリに書くファイル
  (`fish_variables` / `settings.json` / `lazy-lock.json`) がリポジトリに混ざる。
- **`~/.bashrc` / `~/.zshrc` は奪わず 1 行足すだけ。** 共有サーバーで管理者が配った rc を壊さないため。
- **chsh で fish にしない。** mise の fish は `/etc/shells` に無く、登録に root が要る。対話 bash / zsh から exec する。
- **mise は入れるときだけ使う。** shims も `mise activate` も使わず、`install.sh tools` が実体を `~/.local/bin` に symlink する。
  どちらも実行のたび / プロンプトのたびに mise 本体を起動するため (実測は plan の追記)。
  `mise upgrade` の後は `./install.sh tools` で張り直す (abbr `mu` が両方やる)。
- **ツールのバージョンは基本 `latest`。** 固定が必要になったツールだけ `config.toml` に版を書く。
- **`~/.config/nvim` は原則管理外。** LazyVim starter を初回だけ取得する。
  例外は `home/.config/nvim/lua/plugins/*.lua` (lazy.nvim が読むだけなので symlink で困らない)。
- **`~/.claude/settings.json` と auto memory も管理外。** Claude Code 自身が書き換えるファイル。
- **abbreviation (`abbr`) であって alias ではない。** 履歴に展開後のコマンドを残し、
  展開後にオプションを足せるようにするため。

## ハマったらここを見る

| 症状 / 知りたいこと | 参照先 |
| --- | --- |
| 何がどの層に入っているか・移行手順 | [README.md](README.md) |
| worktree / 並列エージェント / ghq・gwq の住み分け | [docs/git/git-worktree.md](docs/git/git-worktree.md) |
| GitHub の認証 (https + gh)・ssh 鍵の使い回し | [docs/git/github-auth.md](docs/git/github-auth.md) |
| API キー / トークン / `.env` の扱い (1Password + direnv) | [docs/secrets/1password-direnv.md](docs/secrets/1password-direnv.md) |
| Claude Code の指示ファイルの階層と配り方 | [docs/claude-code/claude-code.md](docs/claude-code/claude-code.md) |
| Codex CLI の認証 / Claude と同じルールを読ませる仕組み | [docs/codex/codex.md](docs/codex/codex.md) |
| `dfi` などの短縮入力の展開先 | [docs/shell/fish-abbr.md](docs/shell/fish-abbr.md) (実行時は `abbr --show`) |
| ターミナル (herdr) のキーバインド・設定反映 | [docs/terminal/herdr.md](docs/terminal/herdr.md) |
| 日本語 LaTeX を latexmk でビルドしたい / `.sty` が足りない | [docs/cli/latexmk.md](docs/cli/latexmk.md) |
| Neovim / LazyVim の責務分担 | [docs/editor/lazyvim.md](docs/editor/lazyvim.md) |
| Windows (WSL2) のセットアップ | [docs/setup/wsl2.md](docs/setup/wsl2.md) |
| macOS のセットアップ / Linux との差分 | [docs/setup/macos.md](docs/setup/macos.md) |
| コンテナでのエラー / UID 不一致 | [docker/debug/README.md](docker/debug/README.md#よくあるエラーと対処) |
| その他の既知の罠 | [README.md「既知のハマりどころ」](README.md#既知のハマりどころ) |
| Nix 時代の設計と経緯 | [docs/archive/nix/](docs/archive/nix/) |

ドキュメントを書くときの細則は `.claude/rules/docs.md` にある (該当ファイルを開いたときだけ読み込まれる)。
