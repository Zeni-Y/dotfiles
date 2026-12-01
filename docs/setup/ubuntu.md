# リモート接続先の Ubuntu でのセットアップ

対象は **SSH で入って使う Ubuntu** (実マシン / VM / 共有サーバ)。
Windows 上に作るなら [wsl2.md](./wsl2.md)、使い捨ての検証なら
[docker/](../../docker/) を使う。

流れは全環境で共通の 2 段:

1. **L0 — root が要るもの** (`scripts/system.sh`)。コンパイラ・ロケール・python3 など。
   sudo が無い共有サーバでは**飛ばす**
2. **L1〜L3 — root が要らないもの** (`./install.sh`)。mise で CLI を入れ、
   `home/` を `~/` に symlink し、git の個人情報などを生成する

層の分け方と理由は [plans/nixless-mise-symlink-redesign.md](../../plans/nixless-mise-symlink-redesign.md)。

WSL2 との一番の違いは SSH まわり:

- **秘密鍵をリモートに置かない。** さらに先のサーバーへ ssh するときは、手元 (WSL2) の
  1Password agent を agent forwarding で持ち込む (→ [5 章](#5-ssh-agent--鍵はリモートに置かない))。
  GitHub との通信は https + `gh` なので、git には agent は要らない
- WSL の agent 中継 (wsl2.md 7-4 章) は使わないので、systemd の有無は関係ない

## 目次

1. [前提の確認](#1-前提の確認)
2. [リポジトリの配置](#2-リポジトリの配置)
3. [L0: root が要るパッケージ (system.sh)](#3-l0-root-が要るパッケージ-systemsh)
4. [初回 install.sh](#4-初回-installsh)
5. [SSH agent — 鍵はリモートに置かない](#5-ssh-agent--鍵はリモートに置かない)
6. [ハマりどころ](#6-ハマりどころ)

---

## 1. 前提の確認

```bash
sudo -v                                  # 通れば root あり。通らなければ共有サーバ扱い
command -v git curl perl python3         # 共有サーバでも大抵ある
```

| 結果 | 進め方 |
| --- | --- |
| `sudo -v` が通る | 3 章で L0 を入れてから 4 章 |
| `sudo -v` が通らない (共有サーバ) | 3 章を飛ばして 4 章。欠けたものは `./install.sh check` が一覧で出すので、その機能は諦める |

`./install.sh` 自体が要るのは `git` と `curl` (mise の取得と LazyVim starter の clone)。
`perl` は Codex 用の `~/.codex/AGENTS.md` の生成 (`scripts/codex-agents.sh`)、
`python3` は [hiraku](../cli/hiraku.md) が使う。

---

## 2. リポジトリの配置

ghq の標準レイアウトに置く。worktree を同じ root に集約するため、
この階層にしておく (→ [git-worktree.md 7 章](../git/git-worktree.md#7-集約派で揃える--gwq-と-herdr-を合わせる))。

```bash
# root がある素の Ubuntu で git が無いときだけ
sudo apt-get update && sudo apt-get install -y git curl ca-certificates

mkdir -p ~/ghq/github.com/Zeni-Y
cd ~/ghq/github.com/Zeni-Y
git clone https://github.com/Zeni-Y/dotfiles.git
cd dotfiles
```

公開リポジトリなので clone に認証は要らない。GitHub との通信はこの後も https のまま
(ssh への書き換えはしない。理由は [github-auth.md](../git/github-auth.md))。
push するマシンでは、4 章の後で `gh auth login` を 1 回する。

---

## 3. L0: root が要るパッケージ (system.sh)

**共有サーバ (sudo 無し) ではこの章を飛ばす。**

まず何が足りないかを見る。引数無しなら表示するだけで何も変えない。

```bash
./scripts/system.sh              # base (packages/apt.txt) の不足を表示
./scripts/system.sh office tex   # 任意のグループも調べる
```

足りないものがあれば入れる。sudo を使うので**人間が実行する**。

```bash
./scripts/system.sh --apply              # base だけ
./scripts/system.sh --apply office tex   # 任意のグループも
```

| グループ | 一覧 | 中身 |
| --- | --- | --- |
| `base` | `packages/apt.txt` | git / curl / xz-utils / locales / build-essential / python3 / perl / socat など |
| `office` | `packages/apt-office.txt` | LibreOffice と日本語フォント (pptx を PDF にして確かめる) |
| `tex` | `packages/apt-tex.txt` | 日本語 LaTeX (→ [latexmk.md](../cli/latexmk.md))。root が無いなら `scripts/texlive.sh` |

`scripts/system.sh` はパッケージを入れるだけで、ロケールの生成 (`locale-gen`) まではしない。
日本語ロケールが要るなら `sudo locale-gen ja_JP.UTF-8 en_US.UTF-8` も実行する。

---

## 4. 初回 install.sh

`user.env` の個人情報を確認する。旧 `flake.nix` の `userInfo` に相当する。

```bash
$EDITOR user.env
```

| 項目 | 用途 |
| --- | --- |
| `GIT_NAME` / `GIT_EMAIL` | `~/.config/git/local` の `user.name` / `user.email` |
| `GITHUB_USER` | `ghq.user` (`ghq get <repo>` で owner を省略したときの補完先) |
| `WINDOWS_USER` | WSL の agent 中継だけが使う。リモートでは触らなくてよい |

Nix 版と違い、OS のユーザー名を揃える必要は無い (`$HOME` をそのまま使う)。

**Nix + Home Manager 版から移行するマシンでは**、先に Home Manager の symlink を外す。
外さないと `~/.config/fish/` などが Nix store へのディレクトリ symlink のまま残り、
`install.sh link` が次のように止まる。

```
✗ /home/zenimoto/.config/... が symlink になっている (→ /nix/store/...)。Home Manager の名残なら先に `home-manager uninstall` を実行する。違うなら退避してから再実行する
```

```bash
home-manager uninstall
```

適用する。**本体のチェックアウト (`~/ghq/github.com/Zeni-Y/dotfiles`) から実行する。**
worktree から実行すると symlink の先が worktree になり、worktree を消した瞬間に全部切れるので、
`install.sh` は拒否する。

```bash
./install.sh
```

引数無しだと次の 6 手順を順に実行する。`./install.sh link check` のように選んでも呼べる。
何度実行してもよい。

| 手順 | やること |
| --- | --- |
| `link` | `home/` 以下を `~/` の同じ相対パスへファイル単位で symlink。既存の実ファイルは `~/.local/share/dotfiles/backup/<日時>/` に退避してから張る |
| `rc` | `~/.bashrc` に `~/.config/dotfiles/bashrc` を読む 1 行を足す。`~/.bashrc` 自体は奪わない |
| `env` | `user.env` から `~/.config/git/local` と `~/.config/dotfiles/env` を生成 |
| `tools` | mise を `~/.local/bin` に入れ、`~/.config/mise/config.toml` のツールを入れる |
| `post` | fish プラグイン (fisher)・gwq の fish 統合・LazyVim starter・`~/.codex/AGENTS.md` |
| `check` | L0 の不足と、張られていない symlink を一覧表示 (何も変えない) |

`tools` では mise が版の解決に GitHub API を叩く。未認証だと 1 時間 60 回までで、
ツールが 30 個あると初回で使い切ることがある。`gh` にログイン済みならその token を借りるが、
初回はまだ `gh` が無い。回数制限で落ちたら、入った `gh` でログインしてから流し直す。

```bash
gh auth login
./install.sh tools post check
```

終わったら新しいシェルを開く。bash が `~/.config/dotfiles/bashrc` の末尾で fish に `exec` し、
pure プロンプトが出れば成功。

```bash
exec bash         # → fish に切り替わる
./install.sh check
```

> `link` / `rc` / `env` / `check` は仮の HOME で確認済み。mise でのツール導入 (`tools`) と
> その後の `post` は実機で流していない (未確認)。

以降の運用は fish の短縮入力で回す (→ [fish-abbr.md 3 章](../shell/fish-abbr.md#3-定義済み-abbreviation-一覧))。

| やりたいこと | コマンド |
| --- | --- |
| 設定ファイルを編集した | 何もしない (symlink なので即反映) |
| `home/` にファイルを足した / 消した | `dfi` (= `$DOTFILES_DIR/install.sh`)。`./install.sh link` だけでもよい |
| mise にツールを足した | `dfi`。`./install.sh tools` だけでもよい |
| ツールを更新する / 古いものを見る | `mu` (= `mise upgrade` + `./install.sh tools`) / `mo` (= `mise outdated`) |
| 何が欠けているか見る | `dfc` (= `$DOTFILES_DIR/install.sh check`) |

---

## 5. SSH agent — 鍵はリモートに置かない

リモートに秘密鍵を作らず、**手元の agent を forwarding で持ち込む**。
手元が WSL2 なら鍵は 1Password が持っている
(→ [wsl2.md 7-4 章](./wsl2.md#74-ssh-agent-を-windows-側に一本化する-任意))。

手元の `~/.ssh/config` で対象ホストに `ForwardAgent yes` を付けるか、
都度 `ssh -A` で入る。リモート側で確認:

```bash
ssh-add -l    # 手元の鍵一覧が見えれば forwarding が効いている
```

再接続すると転送ソケット (`SSH_AUTH_SOCK`) のパスは毎回変わるが、
herdr 内のペインには `home/.config/fish/config.fish` の固定パス機構
(`~/.ssh/ssh_auth_sock`) が新しいソケットを届けるので、
開きっぱなしのペインもそのまま使える。

---

## 6. ハマりどころ

- **`ssh-add -l` が `Error connecting to agent`**。
  `-A` を付け忘れたか、`ForwardAgent yes` が対象ホストに効いていない。
  サーバ側で `AllowAgentForwarding no` になっている場合もある
  (`sshd_config` を確認)。
- **herdr の古いペインだけ agent が効かない**。
  固定パスの symlink が古い。herdr の外で新しいシェルを 1 つ開くと
  張り直される (→ `home/.config/fish/config.fish` の「SSH agent」節)。
- **`install.sh` が `worktree (...) から実行している` で止まる**。
  仕様。本体のチェックアウトで実行する。試すだけなら `--force` を付ける
  (symlink と `DOTFILES_DIR` の先が worktree になるので、試した後は本体から
  `./install.sh link env` で張り直す)。
- **`退避した: ~/.xxx → ~/.local/share/dotfiles/backup/<日時>/.xxx`**。
  `link` は実ファイルを上書きせず退避する。fish の管理外のファイル (古いプラグインのコピーや
  以前の dotfiles の関数) も `post` が同じ場所に退避する。中身を見て、残したい設定があれば `home/` 側に移し、
  日時のディレクトリごと消してよい。
- **`Home Manager の名残を削除した`**。参照先の無い `/nix/store` への symlink (Nix をやめた後や、
  nix-portable を試した後の残骸) を `link` が消している。中身は既に失われているので問題ない。
- **一部のツールだけ入らない (`入らなかったツールがある`)**。
  API の回数制限 (4 章) のほか、共有サーバの古い glibc で動かないバイナリが原因になりうる
  (どのツールが何を要求するかは README の「既知のハマりどころ」)。
  `mise ls` で何が欠けているかを見て、その環境で要らなければ放っておいてよい。
  fish の設定は無いコマンドを `command -q` で避けているので、シェル自体は壊れない。
- **`git pull` が `Permission denied (publickey)`**。
  remote が `git@github.com:` のまま。https に直す (→ [github-auth.md](../git/github-auth.md))。
- **push が `Authentication failed`**。このマシンでまだ `gh auth login` していない。
