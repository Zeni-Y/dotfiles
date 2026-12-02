# docs

このリポジトリの補足・詳細ドキュメント集です。全体像とクイックスタートはリポジトリ直下の [README.md](../README.md) をご覧ください。

トピックごとにディレクトリを分けています。各ディレクトリにある `ref-tips*.md` は、他リポジトリの dotfiles（`ref/`）から取り入れ候補を整理したチェックリストです（→ [ref-tips の使い方](#ref-tips-の使い方)）。

## ドキュメント一覧

| カテゴリ | ファイル | 内容 |
| --- | --- | --- |
| [setup/](./setup/) | [ubuntu.md](./setup/ubuntu.md) | リモート接続先の Ubuntu / root 権限のない共有サーバーでのセットアップ手順と SSH agent forwarding |
| [shell/](./shell/) | [fish-abbr.md](./shell/fish-abbr.md) | fish の補完の仕組み・短縮入力（abbreviation）の一覧と追加方法 |
| | [ref-tips.md](./shell/ref-tips.md) | fish の abbr / functions / key bindings の導入候補 |
| [git/](./git/) | [git-worktree.md](./git/git-worktree.md) | git worktree のライフサイクル・`ghq` / `herdr` / Claude Code の使い分け・並列エージェント運用 |
| | [github-auth.md](./git/github-auth.md) | GitHub との通信を HTTPS + `gh` 認証にする方針・remote を HTTPS へ変更する方法・SSH 鍵の運用 |
| | [ref-tips.md](./git/ref-tips.md) | git alias / カスタム `git-*` / git-hooks の導入候補 |
| [editor/](./editor/) | [lazyvim.md](./editor/lazyvim.md) | Neovim + [LazyVim](https://www.lazyvim.org/) の使い方・dotfiles との責務分担・プラグイン管理 |
| | [ref-tips.md](./editor/ref-tips.md) | Neovim のキーマップ / プラグインの導入候補 |
| [terminal/](./terminal/) | [herdr.md](./terminal/herdr.md) | [herdr](https://herdr.dev/)（ターミナルマルチプレクサ）の使い方・キーバインド・設定反映フロー |
| [claude-code/](./claude-code/) | [claude-code.md](./claude-code/claude-code.md) | Claude Code の指示ファイル（`CLAUDE.md` / `rules/`）の階層とシンボリックリンクでの配布方法 |
| | [ref-tips.md](./claude-code/ref-tips.md) | `CLAUDE.md` / agents / skills / hooks の導入候補 |
| [codex/](./codex/) | [codex.md](./codex/codex.md) | Codex CLI（OpenAI）の導入・認証・`AGENTS.md` を Claude Code と共通化する仕組み |
| [cli/](./cli/) | [hiraku.md](./cli/hiraku.md) | リモートの Markdown / HTML / 画像 / PDF / 音声をローカルのブラウザで見る `hiraku` コマンドの使い方と設計 |
| | [latexmk.md](./cli/latexmk.md) | 日本語 LaTeX（`platex` + `pbibtex` + `dvipdfmx`）を `latexmk` でビルドする構成・`~/.latexmkrc`・パッケージ追加 |
| | [ref-tips-tools.md](./cli/ref-tips-tools.md) | delta, bit, comma, lazygit, dust などの導入候補 |
| | [ref-tips-scripts.md](./cli/ref-tips-scripts.md) | `bin/` 以下の便利スクリプト群の導入候補 |
| [secrets/](./secrets/) | [1password-direnv.md](./secrets/1password-direnv.md) | API キー・トークン・`.env` を 1Password CLI + `direnv` で管理する構成と `use op` の使い方 |
| [archive/](./archive/) | [README.md](./archive/README.md) | 利用を終了したツールの資料と終了理由 |
| | [nix/](./archive/nix/) | 旧 Nix 時代の資料（Nix の概念・Home Manager・fish と Nix の PATH） |

---

## どこを見ればいいか（逆引き索引）

| 知りたいこと | 参照先 |
| --- | --- |
| 初回導入したい / 全体像を知りたい | [README.md](../README.md) |
| リモートの Ubuntu / 共有サーバーに導入したい | [setup/ubuntu.md](./setup/ubuntu.md) |
| リモートからさらに先のサーバーへ秘密鍵を置かずに SSH したい | [setup/ubuntu.md 5 章](./setup/ubuntu.md#5-ssh-agent--鍵はリモートに置かない) |
| API キーやトークンを `.env` に平文で置きたくない | [secrets/1password-direnv.md](./secrets/1password-direnv.md) |
| `use op` が空になる / 1Password セッションが切れる | [secrets/1password-direnv.md 7 章](./secrets/1password-direnv.md#7-トラブルシューティング) |
| `git push` で認証が通らない / 別マシンでも同じ SSH 鍵を使いたい | [git/github-auth.md](./git/github-auth.md) |
| root 権限のない共有サーバーで何が使えるか知りたい | [README.md「6. 仕組みとディレクトリ構成」](../README.md#6-仕組みとディレクトリ構成) |
| `./install.sh` の日々の使い方 / どこに何を追加するか知りたい | [README.md「4. 日常の運用」](../README.md#4-日常の運用) / [「5. カスタマイズ方法」](../README.md#5-カスタマイズ方法どこに何を追加するか) |
| ツールが設定ファイルを書き換えたときの対処を知りたい | [README.md「7. よくあるトラブルと対処法」](../README.md#7-よくあるトラブルと対処法) |
| Nix 構成から現在の構成へ移行した理由を知りたい | [plans/nixless-mise-symlink-redesign.md](../plans/nixless-mise-symlink-redesign.md) |
| ターミナルで新しいタブ / ペイン / workspace を開きたい | [terminal/herdr.md 4 章](./terminal/herdr.md#4-基本操作-キーバインド) |
| ペインの出力を遡りたい / コピーしたい | [terminal/herdr.md 5 章](./terminal/herdr.md#5-ペインの操作-分割スクロールコピー) |
| セッションを残したままターミナルを閉じたい | [terminal/herdr.md 3 章](./terminal/herdr.md#3-起動デタッチ終了-ランタイムのライフサイクル) |
| 複数の AI コーディングエージェントを並列に走らせたい | [git/git-worktree.md 8 章](./git/git-worktree.md#8-並列エージェント運用のレシピ) |
| リモートの Markdown / HTML / 画像 / PDF / 音声を手元のブラウザで見たい | [cli/hiraku.md](./cli/hiraku.md) |
| 日本語 LaTeX を `latexmk` でビルドしたい | [cli/latexmk.md](./cli/latexmk.md) |
| `.sty` が見つからない / 和文フォントが埋め込まれない | [cli/latexmk.md 6 章](./cli/latexmk.md#6-ハマりどころ) |
| worktree の置き場所の考え方を知りたい（`ghq` との関係） | [git/git-worktree.md 5 章](./git/git-worktree.md#5-置き場所の設計--集約派と隔離派) |
| clone と worktree を `~/ghq` に集約したい（`gwq`） | [git/git-worktree.md 7 章](./git/git-worktree.md#7-集約派で揃える--gwq-と-herdr-を合わせる) |
| worktree を消したのにブランチが残る / 消せない | [git/git-worktree.md 4 章](./git/git-worktree.md#4-ライフサイクル-素の-git) |
| リポジトリや worktree へ素早く移動したい（`dev` / `gwq cd`） | [git/git-worktree.md 7-3 章](./git/git-worktree.md#7-3-移動を作る--シェル統合と-dev) |
| Claude Code に毎回同じ指示を出さずに済ませたい | [claude-code/claude-code.md 2 章](./claude-code/claude-code.md#2-指示ファイルの階層) |
| Claude Code の共通ルールを追加・修正したい | [claude-code/claude-code.md 4 章](./claude-code/claude-code.md#4-このリポジトリでの配り方) / [5 章](./claude-code/claude-code.md#5-ルールを足す直す手順) |
| `~/.claude/CLAUDE.md` 編集時の注意点を知りたい | [claude-code/claude-code.md 8 章](./claude-code/claude-code.md#8-ハマりどころ) |
| Codex CLI を使いたい / 認証したい | [codex/codex.md 2 章](./codex/codex.md#2-認証) |
| Claude Code と Codex に同じルールを読ませたい | [codex/codex.md 4 章](./codex/codex.md#4-このリポジトリでの配り方) |
| `gst` などの短縮入力の展開先を知りたい | [shell/fish-abbr.md 3 章](./shell/fish-abbr.md#3-定義済み-abbreviation-一覧)（実行時は `abbr --show`） |
| コマンドのオプション補完の仕組みを知りたい | [shell/fish-abbr.md 1 章](./shell/fish-abbr.md#1-補完はほぼ何もしなくても効く) |
| Neovim / LazyVim の基本キー操作を知りたい | [editor/lazyvim.md 4 章](./editor/lazyvim.md#4-基本操作) |
| Neovim にプラグインや LSP を追加したい | [editor/lazyvim.md 5 章](./editor/lazyvim.md#5-設定を変える) / [6 章](./editor/lazyvim.md#6-lspフォーマッタリンタ) |
| なぜ Neovim の設定が dotfiles 管理外なのか知りたい | [editor/lazyvim.md 1 章](./editor/lazyvim.md#1-責務の分担) |

---

## ref-tips の使い方

`ref/ryoppippi-dotfiles` と `ref/kawarimidoll-dotfiles` から、本リポジトリへ取り入れる価値がありそうな設定や tips を抽出したチェックリストです。各カテゴリ配下に `ref-tips*.md` として配置しています。

> **注記**: 抽出当時の本リポジトリは Nix + Home Manager 構成でした。対象は Linux のみのため、macOS 専用項目（Karabiner / Homebrew Cask / `defaults write` など）は除外しています。各項目の「実装メモ」に記載されている Nix モジュール名は、現在の `home/` 以下の該当ファイルに読み替えてください。

1. 各ファイルを開いて候補を確認します。
2. 採用したい項目の `- [ ]` を `- [x]` に書き換えます。
3. 次回の作業時にそのファイルを指定すると、`[x]` が付いた項目のみ実装します。

```fish
# チェック済み項目を一覧表示する
git grep -n '\- \[x\]' docs/
```

各項目は以下の形式で記載されています。

```markdown
### - [ ] 項目名

- **概要**: 何をするものか
- **参照**: ref/<repo>/<path>
- **メリット**: 採用すると得られるもの
- **デメリット/コスト**: トレードオフ
- **使い方**: どう発動するか
- **実装メモ**: 自分のリポジトリのどこに置くか
```

出典（どちらも `ref/` にクローン済み・gitignore 対象・参照専用）:

- `ref/ryoppippi-dotfiles/` — Nix Flake + Home Manager 構成。AI / エージェント統合が充実
- `ref/kawarimidoll-dotfiles/` — zsh + zeno + mini.nvim。シェル体験と Git 周辺の自作スクリプトが豊富
