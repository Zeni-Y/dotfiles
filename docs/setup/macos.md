# macOS (Apple Silicon) でのセットアップ

対象は **手元の MacBook (Apple Silicon)**。Linux と同じく
**L0 (`scripts/system.sh`) → `./install.sh` (L1〜L3)** の流れで `~/` だけを扱う。
nix-darwin や Homebrew による OS 全体の管理はしない。

> この資料の macOS 固有の手順は、Nix をやめた構成に作り直してから **macOS 実機では流していない (未確認)**。
> Linux で仮の HOME を使って確認したのは `link` / `rc` / `env` / `check` の共通部分だけ。

Linux との違いは次の 4 点だけで、あとは `home/` 以下の同じファイルを symlink する。

| 違い | どこで吸収しているか |
| --- | --- |
| ログインシェルが zsh | `./install.sh rc` が `~/.zshrc` に 1 行足し、`home/.config/dotfiles/zshrc` が対話 zsh から fish に exec する |
| WezTerm がこのマシン上で描画する (本体とフォントが要る) | `packages/Brewfile` (WezTerm と Nerd Font) を `scripts/system.sh` が入れる |
| C コンパイラは Xcode CLT の clang | L0 は Xcode CLT。`packages/apt.txt` は macOS では使わない |
| WSL の ssh-agent 中継は無関係 | `~/.config/systemd/user/` にファイルは置かれるが、macOS に systemd は無いので何も起きない |

mise は `install.sh` が `macos-arm64` のバイナリを取得する。ツールの一覧
(`home/.config/mise/config.toml`) は Linux と共通。

## 目次

1. [前提の確認](#1-前提の確認)
2. [L0: Homebrew で入れるもの (system.sh)](#2-l0-homebrew-で入れるもの-systemsh)
3. [初回 install.sh](#3-初回-installsh)
4. [何が置き換わるか](#4-何が置き換わるか)
5. [ハマりどころ](#5-ハマりどころ)

---

## 1. 前提の確認

```bash
xcode-select -p   # /Library/Developer/CommandLineTools が出れば OK
```

CLT が無ければ `xcode-select --install`。git と clang はここから来る。
`curl` と `perl` は macOS に最初からある。

## 2. L0: Homebrew で入れるもの (system.sh)

macOS の L0 は GUI アプリとフォントだけで、`packages/Brewfile` に書いてある
(WezTerm 本体・FiraCode Nerd Font・Hack Nerd Font)。CLI ツールは Linux と同じく mise が入れる。

Homebrew は管理しない (入っていれば使うだけ)。無ければ <https://brew.sh> の手順で入れる。
WezTerm とフォントを手で入れるなら Homebrew も要らない。

```bash
cd ~/ghq/github.com/Zeni-Y/dotfiles-nix
./scripts/system.sh            # Brewfile の不足を表示するだけ
./scripts/system.sh --apply    # brew bundle --file packages/Brewfile
```

macOS では `office` / `tex` のグループ指定は無視される。

## 3. 初回 install.sh

リポジトリはどこに clone してもよい。`dfi` / `dfc` などの短縮入力は `$DOTFILES_DIR`
(`./install.sh env` が `install.sh` の置き場所から書き出す) に展開される。
worktree を集約する都合で `~/ghq/github.com/Zeni-Y/dotfiles-nix` を勧める
(→ [git-worktree.md 7 章](../git/git-worktree.md#7-集約派で揃える--gwq-と-herdr-を合わせる))。

`user.env` の個人情報を確認する (`WINDOWS_USER` は macOS では使われない)。

```bash
cd ~/ghq/github.com/Zeni-Y/dotfiles-nix
$EDITOR user.env
```

**Nix + Home Manager 版から移行する場合**は先に Home Manager の symlink を外す。
外さないと `~/.config/fish/` などが Nix store への symlink のまま残り、
`install.sh link` が `... が symlink になっている (→ /nix/store/...)` で止まる。

```bash
home-manager uninstall
```

適用する。本体のチェックアウトから実行する (worktree からは拒否される)。

```bash
./install.sh
```

手順の中身は [ubuntu.md 4 章](./ubuntu.md#4-初回-installsh) と同じ。
mise の GitHub API 回数制限で `tools` が落ちたら、入った `gh` で `gh auth login` してから
`./install.sh tools post check` を流し直す。

終わったら**新しいターミナルを開く**。対話 zsh が `~/.config/dotfiles/zshrc` の末尾で
fish に exec し、pure プロンプトが出れば成功 (未確認)。

```bash
./install.sh check
```

以降の運用 (`dfi` / `dfc` / `mu` / `mo`) は Linux と同じ
(→ [ubuntu.md 4 章の表](./ubuntu.md#4-初回-installsh))。

## 4. 何が置き換わるか

- **`~/.zshrc`** は置き換えない。末尾に
  `[ -r "$HOME/.config/dotfiles/zshrc" ] && . "$HOME/.config/dotfiles/zshrc"  # dotfiles`
  の 1 行が足されるだけ。Nix 版で `~/.zshrc` が Home Manager の生成物になっていたマシンでは、
  `home-manager uninstall` で消えた後に `install.sh rc` がこの 1 行だけのファイルを作る。
  元の `~/.zshrc` にあった `~/.local/bin` と `~/.unity/bin` の PATH 追加は
  `home/.config/dotfiles/zshrc` に移してある。ほかに書き足していたものがあれば、
  `~/.zshrc.backup` (Nix 版の初回 switch が退避したもの) を見て、`~/.zshrc` か
  `home/.config/dotfiles/zshrc` に移す。
- **`~/.zprofile`** は触らない。Nix 版では Home Manager の生成物で、Homebrew の `brew shellenv` を
  そこで読んでいたが、今は `home/.config/dotfiles/zshrc` の先頭で読む。
  exec した fish はその PATH を引き継ぐ。
- **WezTerm.app** は `packages/Brewfile` の cask で `/Applications` に入る
  (Nix 版の `~/Applications/Home Manager Apps/` は使わない)。
- **フォント** も `packages/Brewfile` の cask で入る (Nix 版の `~/Library/Fonts/HomeManager/` は使わない)。
- **PATH の順序**は `~/.local/bin` (mise のツールへの symlink を含む) → `~/.unity/bin` → Homebrew の順。
  Homebrew で入れた gh などが残っていても、mise 版が先に来る。

## 5. ハマりどころ

- **ログインシェルは zsh のまま。** `chsh -s` で fish にしない。mise の fish は
  `/etc/shells` に載っておらず (載せるにはシステム領域を触る)、fish を
  壊したときに素の zsh に戻れなくなるため。fish に切り替えずに zsh で入りたいときは
  `DOTFILES_NO_FISH=1 zsh` か `zsh -f`。
- **`scripts/system.sh` が `Homebrew が無い (https://brew.sh)` で止まる。**
  Homebrew を入れるか、WezTerm とフォントを手で入れてこの章を飛ばす。
