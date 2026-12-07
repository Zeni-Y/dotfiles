# CLAUDE.md

`dotfiles` — Linux (Ubuntu / Docker / root の無い共有サーバー) のホームディレクトリを揃える dotfiles。
以前は Nix + Home Manager 版の `dotfiles-nix` だった (2026-12 に改名)。
root が要るもの (apt の一覧) と要らないもの (mise のツール・`home/` の symlink) を分け、
その環境で入るものだけ入れる。CI もテストも無い。設計は `docs/archive/nix/nixless-mise-symlink-redesign.md`。

worktree・ブランチ・コミット・PR の作法は全プロジェクト共通なので `~/.claude/CLAUDE.md` と
`~/.claude/rules/` にある (**このリポジトリの `home/.claude/` がその配布元**)。
ここには dotfiles 固有のことだけを書く。

## 絶対に守ること

- **本体のチェックアウトで `./install.sh` を実行しない。** `~/` 全体に効くので、適用は人間が行う。
  エージェント側の検証は仮の HOME で行う (worktree からは `--force` が要る):
  ```bash
  S=$(mktemp -d); HOME=$S ./install.sh --force -y link check
  shellcheck -x install.sh scripts/*.sh
  shellcheck -s bash home/.config/dotfiles/bashrc
  for f in home/.config/fish/config.fish home/.config/fish/*/*.fish; do fish -n "$f"; done
  ```
- **`./install.sh system` に y と答えない** (sudo を使う)。端末の無いエージェントの実行では
  聞かれずに n 扱いになり、不足を表示するだけなので、それなら可。
- **`home/` の下は `~/` に symlink される。** ここに置いたファイルはそのまま全マシンの `~/` に現れる。
  秘密情報や、ツール自身が書き換えるファイル (`~/.claude/settings.json` など) を置かない。
- **`ref/` を編集しない。** 他人の dotfiles のクローン (gitignore 済み)。読むのは自由。

## スコープ (勝手に広げない)

- 対象は **Linux (Ubuntu などの UNIX) だけ**。`~/` だけを扱う。WSL・macOS・手元の GUI ターミナルの設定
  は対象外 (2026-12 に外した)。OS で分岐するコードを足さない。
- **root が無い環境を第一級に扱う。** L1〜L3 (`./install.sh`) は root 無しで完結させる。
  root が要るものは `packages/` に足し、無い環境では `./install.sh check` が欠けを報告するだけにする。
- 一度設計から外したもの (Nix / Home Manager / nix-portable / chezmoi / tmux / zellij / TUI 版 herdr / Zed / hiraku / latexmk・TeX Live / WSL・macOS 対応) を
  再導入する提案はしない。ターミナルは手元の herdr app (GUI) を使い、リモート側には `herdr-core` の設定だけを置く。

## どこに何があるか

| パス | 役割 |
| --- | --- |
| `install.sh` | 入口。引数無しは対話式で全段階、段階名 (system / link / tools / post / check) を付けるとその段階だけ |
| `user.env` | 個人情報 (git のコミッタ名・メール・GitHub owner) |
| `home/` | `~/` に同じ相対パスで symlink するファイル |
| `home/.config/mise/config.toml` | L1: root 無しで入れる CLI ツールの一覧 |
| `home/.config/fish/` | fish の設定。PATH は `conf.d/00-dotfiles.fish`、abbr は `conf.d/abbr.fish` |
| `home/.config/dotfiles/` | bash の設定 (`~/.bashrc` の末尾から 1 行で読む) |
| `home/.claude/` | **`~/.claude/CLAUDE.md` と `~/.claude/rules/` の配布元** |
| `packages/` | L0: root が要るもの (`apt*.txt`) |
| `scripts/` | `codex-agents.sh` (`~/.codex/AGENTS.md` を生成) / `lib.sh` |
| `docker/` | `working` (常駐開発) / `debug` (sudo の無いユーザーで試す箱) |
| `docs/` | 補足資料。足したら README と `docs/README.md` の索引にも行を足す |
| `ref/` | 他人の dotfiles (gitignore 済み・参照専用) |

置き場所に迷ったら: **root 無しで入るツールは mise、設定ファイルは `home/` の該当パス、
root が要るものは `packages/`**。

## カスタマイズ方法 (どこに何を追加・変更するか)

設定の追加・変更や日常のメンテナンスは、基本的に Coding Agent が担当する。
変更したら同じ PR で関連ドキュメントも更新し、マージ後に人間が実行すべき反映コマンドを案内する。

| 追加・変更したいもの | 編集する場所 | 合わせて更新する場所 / 注意点 | マージ後に人間へ案内する反映コマンド |
| --- | --- | --- | --- |
| root 不要で導入できる CLI ツール | `home/.config/mise/config.toml` | 古い glibc の共有サーバーでも動くよう、Linux (x64) 向けは musl 版があれば明示指定する (`readelf -lW <バイナリ> \| rg INTERP` で動的リンクの有無を確認) | `./install.sh tools` (`dfi tools`) |
| root が必要なシステムパッケージ | `packages/apt.txt` | 任意グループを追加するときは `packages/apt-<group>.txt` を作り、`install.sh` の `GROUP_DESC` にも説明を足す | `./install.sh system` |
| ツールの設定ファイル | `home/.config/<tool>/...` | 必ずファイル単位で symlink されるよう配置する。ツール自身が書き換えるファイルは置かない | 新規追加・削除時のみ `./install.sh link` (`dfi link`) |
| fish の環境変数・PATH | `home/.config/fish/conf.d/00-dotfiles.fish` | bash 側の `home/.config/dotfiles/bashrc` も必要に応じて同期する | シェル再起動 |
| fish の短縮入力 (abbreviation) | `home/.config/fish/conf.d/abbr.fish` | `docs/shell/fish-abbr.md` の一覧も同期する | シェル再起動 (または `source`) |
| fish の関数 | `home/.config/fish/functions/<name>.fish` | — | 新規追加・削除時のみ `./install.sh link` (`dfi link`) |
| fish プラグイン | `home/.config/fish/fish_plugins` | — | `fisher update` (または `./install.sh post`) |
| 個人情報 (Git の名前・メールなど) | `user.env` | — | `./install.sh link` (`dfi link`) |
| Claude Code / Codex 共通の指示 | `home/.claude/` | Codex に常時載せる新規ファイルは `scripts/codex-agents.sh` の `files=(...)` にも追加する。共通ルール内のブランチ接頭辞は必ず `claude/<topic>` で統一する (`scripts/codex-agents.sh` が置換するため) | Claude は新規追加・削除時のみ `./install.sh link`、Codex は `./install.sh post` |
| ドキュメント | `docs/<category>/<topic>.md` | `README.md` と `docs/README.md` の索引も更新 (→ `.claude/rules/docs.md`) | 不要 |

## 日常の運用 (変更種別ごとの反映・メンテコマンド)

エージェントは本体の `$HOME` に対して `./install.sh` を実行しない。
作業完了後、または人間から運用方法を聞かれたときは、変更内容に応じて以下を案内する (カッコ内は fish 短縮入力)。

| やりたいこと / 変更内容 | 人間が実行するコマンド |
| --- | --- |
| 既存の設定ファイルを修正しただけ | コマンド不要 (symlink 越しに即反映。シェルや対象ツールを再起動) |
| `home/` にファイルを追加・削除した | `./install.sh link` (`dfi link`) ※ `dfi` のみだと対話形式で全段階を実行 |
| `user.env` を編集した | `./install.sh link` (`dfi link`) |
| `home/.config/mise/config.toml` にツールを追加・変更した | `./install.sh tools` (`dfi tools`) |
| 削除したツールを手元から片付ける | `mise uninstall <tool> && ./install.sh tools` |
| ツールを更新する / 古いツールを確認する | `mise upgrade && ./install.sh tools` (`mu`) / 確認は `mise outdated` (`mo`) |
| `mise` 本体を更新する | `mise self-update` |
| システムパッケージ (`packages/`) を追加した | `./install.sh system` |
| fish プラグインや Codex 向け `AGENTS.md` を再生成する | `./install.sh post` |
| 環境の状態や不足を確認する | `./install.sh check` (`dfc`) |
| 設定を以前の状態に戻す | `git log` / `git revert` (世代ロールバック機能は無い) |

## 意図的にそうしているもの (「きれいにする」提案をしない)

- **symlink はファイル単位。** ディレクトリごとにすると、ツールが同じディレクトリに書くファイル
  (`fish_variables` / `settings.json` / `lazy-lock.json`) がリポジトリに混ざる。
- **`~/.bashrc` は奪わず 1 行足すだけ。** 共有サーバーで管理者が配った rc を壊さないため。
- **chsh で fish にしない。** mise の fish は `/etc/shells` に無く、登録に root が要る。対話 bash から exec する。
- **mise は入れるときだけ使う。** shims も `mise activate` も使わず、`install.sh tools` が実体を `~/.local/bin` に symlink する。
  どちらも実行のたび / プロンプトのたびに mise 本体を起動するため (実測は `docs/archive/nix/nixless-mise-symlink-redesign.md` の追記)。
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
| herdr app (`herdr-core`) のリモート側設定 | [docs/terminal/herdr.md](docs/terminal/herdr.md) |
| Neovim / LazyVim の責務分担 | [docs/editor/lazyvim.md](docs/editor/lazyvim.md) |
| Ubuntu / 共有サーバーのセットアップ | [docs/setup/ubuntu.md](docs/setup/ubuntu.md) |
| コンテナでのエラー / UID 不一致 | [docker/debug/README.md](docker/debug/README.md#よくあるエラーと対処) |
| その他の既知の罠 | [README.md「6. よくあるトラブルと対処法」](README.md#6-よくあるトラブルと対処法) |
| Nix 時代の設計と経緯 | [docs/archive/nix/](docs/archive/nix/) |

ドキュメント作成の細則は `.claude/rules/docs.md` を参照。
