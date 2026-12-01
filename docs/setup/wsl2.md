# Windows (WSL2) でのセットアップ

Windows 上でこのリポジトリの環境を再現する手順です。
**WSL2 の Ubuntu 24.04 を「実機の Ubuntu」として扱い、[ubuntu.md](./ubuntu.md) と同じ
「L0 (`scripts/system.sh`) → `./install.sh`」の流れに合流させる**のが方針で、
WSL 固有の作業は最初の 3 節 (WSL の導入 / systemd の有効化 / 置き場所) と
Windows 側の仕上げに集約されています。

> **対象**: Ubuntu と同じ `./install.sh` (L1〜L3) + `scripts/system.sh` (L0)。
> 層の分け方は [plans/nixless-mise-symlink-redesign.md](../../plans/nixless-mise-symlink-redesign.md)。
>
> Windows 側の準備 (フォント・ターミナル・1Password ssh-agent) は
> [7 章](#7-windows-側の仕上げ) にまとめています。Linux 側だけ終わらせても、
> フォントが無いと herdr や LazyVim のアイコンが豆腐になります。
>
> SSH で入るリモートの Ubuntu に作る場合はここではなく
> [ubuntu.md](./ubuntu.md) を見てください。

---

## 目次

1. [なぜ WSL2 か (Docker との使い分け)](#1-なぜ-wsl2-か-docker-との使い分け)
2. [WSL2 のインストール](#2-wsl2-のインストール)
3. [systemd を有効化する](#3-systemd-を有効化する)
4. [リポジトリを置く場所](#4-リポジトリを置く場所)
5. [L0: root が要るパッケージ (system.sh)](#5-l0-root-が要るパッケージ-systemsh)
6. [初回 install.sh](#6-初回-installsh)
7. [Windows 側の仕上げ](#7-windows-側の仕上げ)
8. [WSL 固有のハマりどころ](#8-wsl-固有のハマりどころ)
9. [作り直し方](#9-作り直し方)

---

## 1. なぜ WSL2 か (Docker との使い分け)

このリポジトリには `docker/` 配下に検証用・常駐開発用のコンテナが用意されていますが、
**Windows 上の日常環境としては WSL2 が適しています**。

| 観点 | WSL2 | Docker (`docker/working`) |
| --- | --- | --- |
| このリポジトリの想定 | Ubuntu 上で `./install.sh` を流す。**実機の Ubuntu そのもの** | 同じ `./install.sh` をイメージに焼き込む。副次的な位置づけ |
| systemd | 有効化できる。WSL の ssh-agent 中継 (7-4 章) を user service で常駐させられる | 無い。sshd を PID 1 で動かすだけ |
| 永続性 | `$HOME` がそのまま残り、`home/` を編集すれば symlink 越しに即反映 | コンテナが揮発するので dotfiles をイメージに焼き込む (初回ビルドは数分〜十数分、未確認) |
| ターミナル | Windows 側の WezTerm / Windows Terminal から直接起動できる | SSH で入る前提。GUI ターミナルの設定は使われない |
| 階層 | ネイティブ | Docker Desktop for Windows のバックエンドは WSL2。**WSL の上に一段乗る** |

最後の行が効きます。Windows で Docker を使うなら結局下に WSL2 がいるので、
常用環境なら間に何も挟まない方が速くて壊れにくい。

Docker 側を使うのは次のようなときです (WSL2 の中で Docker を動かせるので排他ではありません):

- `install.sh` の変更を、sudo の無いまっさらなユーザーで何度も検証したい → [`docker/debug`](../../docker/debug/README.md)
- リモートに置く常駐開発環境を作りたい → [`docker/working`](../../docker/working/README.md)

---

## 2. WSL2 のインストール

PowerShell を**管理者権限で**開いて実行します。

```powershell
wsl --install -d Ubuntu-24.04
```

インストール後、WSL 本体を最新にしておきます。次の 3 章で使う systemd 対応が
古い WSL には入っていないためです。

```powershell
wsl --update
wsl --version      # WSL バージョン 0.67.6 以上であること
```

> `wsl --version` が「認識されていない」旨のエラーになる場合、Windows 同梱の古い WSL が
> 動いています。`wsl --update` で Microsoft Store 版に上げてください
> (Windows 10 では Store 版が必須)。

### ユーザー名

初回起動時に UNIX ユーザー名とパスワードを聞かれます。名前は何でも構いません。
`install.sh` は `$HOME` をそのまま使うので、Nix 版のように `userInfo.username` と
揃える必要はなくなりました。

WSL の既定ユーザーは `sudo` グループに入っているので、5 章の L0 はそのまま入れられます。
念のため確認するなら:

```bash
sudo -v      # パスワードを聞かれて通れば OK
```

### 最小限の apt パッケージ

clone に必要なものだけ先に入れます。残りの L0 は 5 章の `scripts/system.sh` がまとめて入れます。

```bash
sudo apt update
sudo apt install -y curl ca-certificates git
```

---

## 3. systemd を有効化する

**WSL 固有の作業で一番重要なのがこの章です。**

Nix 版では Nix のインストール方式を決めるために必須でしたが、新しい構成で systemd を使うのは
**Windows 側 ssh-agent への中継 (7-4 章) だけ**です。中継は
`~/.config/systemd/user/wsl-ssh-agent-relay.service` (配布元は
`home/.config/systemd/user/wsl-ssh-agent-relay.service`) という user service で常駐させるので、
systemd が無いと起動できません。7-4 章を使わないなら飛ばしても構いませんが、
後から入れるのも手間なので有効にしておくことを勧めます。

WSL2 は既定で systemd が無効なので、有効化します。

```bash
sudo tee /etc/wsl.conf >/dev/null <<'EOF'
[boot]
systemd=true
EOF
```

PowerShell 側で WSL を一度落とします (再起動しないと反映されません)。

```powershell
wsl --shutdown
```

もう一度 Ubuntu を開いて確認します。

```bash
ls -d /run/systemd/system     # ディレクトリが見えれば OK
systemctl is-system-running   # running か degraded なら OK
```

> `degraded` は一部のユニットが起動に失敗しているだけで、user service を動かす分には問題ありません。

---

## 4. リポジトリを置く場所

**Linux 側のホーム配下、`~/ghq/github.com/Zeni-Y/dotfiles-nix` に置いてください。**
ghq の標準レイアウト (`<root>/<host>/<owner>/<repo>`) です。

```bash
mkdir -p ~/ghq/github.com/Zeni-Y
git clone https://github.com/Zeni-Y/dotfiles-nix.git ~/ghq/github.com/Zeni-Y/dotfiles-nix
cd ~/ghq/github.com/Zeni-Y/dotfiles-nix
```

場所そのものは決め打ちではありません。`dfi` / `dfc` などの短縮入力は
`$DOTFILES_DIR` (`./install.sh env` が `install.sh` の置き場所から書き出す) に展開されるので、
どこに置いても動きます (→ [docs/shell/fish-abbr.md](../shell/fish-abbr.md))。

それでも host/owner の階層まで含めた形を勧めるのは、git worktree を同じ `~/ghq` に
集約して `ghq list | fzf` 一発で行き来できるようにするためです
(→ [docs/git/git-worktree.md 7 章](../git/git-worktree.md#7-集約派で揃える--gwq-と-herdr-を合わせる))。
`install.sh` を流して ghq が入った後なら、2 台目以降は次でも取得できます。

```bash
ghq get github.com/Zeni-Y/dotfiles-nix
```

### `/mnt/c/...` に置いてはいけない

Windows 側のドライブは 9p (WSL2) 経由でマウントされており、次の問題があります。

- **遅い**。git や mise のような小さいファイルを大量に触る処理が体感で数倍〜十数倍遅くなる
- **パーミッションと symlink が正しく扱えない**。`install.sh link` は `home/` 以下への symlink を
  `~/` に張って回るので、これは致命的
- `git status` が全ファイル変更扱いになるなど、パーミッション由来の誤検知が起きる

Windows 側のファイルを編集したいときは、逆に **Windows のエディタから WSL を開く**
(VS Code の WSL 拡張、`\\wsl$\Ubuntu-24.04\home\zenimoto\...`) のが正解です。

### GitHub の認証

GitHub とは https で通信し、認証は `gh` に任せます (ssh 鍵は使いません。理由は
[github-auth.md](../git/github-auth.md))。公開リポジトリの clone には何も要りません。
push するには、`./install.sh` の後に mise が入れた `gh` で 1 回ログインします。

```bash
gh auth login --hostname github.com --git-protocol https
```

サーバーへ ssh で入るための鍵は 1Password に置き、
[7-4 章](#74-ssh-agent-を-windows-側に一本化する-任意) で中継します。

---

## 5. L0: root が要るパッケージ (system.sh)

```bash
cd ~/ghq/github.com/Zeni-Y/dotfiles-nix
./scripts/system.sh            # packages/apt.txt の不足を表示するだけ (何も変えない)
./scripts/system.sh --apply    # 足りないものを sudo apt-get install で入れる
```

`packages/apt.txt` には WSL の agent 中継に使う `socat` も入っています。
LibreOffice (`office`) や日本語 LaTeX (`tex`) が要るなら、グループを足します。

```bash
./scripts/system.sh --apply office tex
```

グループの中身は [ubuntu.md 3 章](./ubuntu.md#3-l0-root-が要るパッケージ-systemsh) と同じです。
`scripts/system.sh` はロケールの生成まではしないので、日本語ロケールが要るなら
`sudo locale-gen ja_JP.UTF-8 en_US.UTF-8` も実行します。

---

## 6. 初回 install.sh

`user.env` を自分の情報に書き換えます (旧 `flake.nix` の `userInfo` に相当)。

```bash
$EDITOR user.env
```

```bash
GIT_NAME=zenimoto
GIT_EMAIL=zeki110922@gmail.com
GITHUB_USER=Zeni-Y       # GitHub の owner 名 (ghq.user になる)
WINDOWS_USER=zeki1       # C:\Users のユーザー名 (7-4 章の ssh-agent 中継用)
```

**Nix + Home Manager 版から移行する場合**は、先に `home-manager uninstall` で Home Manager の
symlink を外してください。外さないと `~/.config/fish/` などが Nix store への symlink のまま残り、
`install.sh link` が `... が symlink になっている (→ /nix/store/...)` で止まります。

適用します。**本体のチェックアウトから**実行してください (worktree からは拒否されます)。

```bash
./install.sh
```

各手順の中身は [ubuntu.md 4 章](./ubuntu.md#4-初回-installsh) にまとめています。
要点は次の 3 つです。

- `home/` と同じパスに実ファイルが既にあれば、上書きされず `*.pre-dotfiles` に退避されます
- `~/.bashrc` は置き換えず、`~/.config/dotfiles/bashrc` を読む 1 行が末尾に足されるだけです
- `tools` は mise が GitHub API を叩きます。回数制限で落ちたら、入った `gh` で
  `gh auth login` してから `./install.sh tools post check` を流し直してください

終わったら新しいシェルを開きます。bash が fish に `exec` で切り替わり、
pure プロンプトが出れば成功です。

```bash
exec bash         # → fish に切り替わる
which nvim herdr  # ~/.local/bin/... (mise のツールへの symlink) が返る
./install.sh check
```

> `link` / `rc` / `env` / `check` は仮の HOME で確認済みです。mise でのツール導入 (`tools`) と
> `post` は WSL の実機では流していません (未確認)。

以降の運用 (`dfi` / `dfc` / `mu` / `mo`) は
[ubuntu.md 4 章の表](./ubuntu.md#4-初回-installsh) と同じです。

---

## 7. Windows 側の仕上げ

ここから先は **Windows 側**の作業です。ターミナルとフォントを解決するのは
Windows のアプリケーションであり、WSL の中ではないことに注意してください。

### 7.1 Nerd Font のインストール (必須)

`home/.config/wezterm/wezterm.lua` は `FiraCode Nerd Font` を指定しています。herdr のステータスライン、
LazyVim のファイルアイコン、`eza --icons` はすべて Nerd Font のグリフに依存するので、
**Windows 側にフォントを入れないと豆腐 (□) だらけになります**。

1. <https://www.nerdfonts.com/font-downloads> から `FiraCode Nerd Font` を取得
2. zip を展開し、`.ttf` を全選択 → 右クリック →「インストール」

WSL の中に `fonts-firacode` を apt で入れても意味がありません
(Linux 側にはフォントを描画する主体がいないため)。

### 7.2 ターミナル

**Windows Terminal** (WSL インストール時に既定で入る) をそのまま使うのが最短です。
プロファイルの `fontFace` を `FiraCode Nerd Font` にすれば、herdr も LazyVim も
そのまま動きます。配色は Catppuccin Mocha を入れると `home/.config/herdr/config.toml` と揃います。

**WezTerm を使う場合は注意点があります。**

`./install.sh link` が置くのは **WSL 内の** `~/.config/wezterm/wezterm.lua` です。
一方 WezTerm は Windows 側で動く GUI アプリなので、読むのは
`%USERPROFILE%\.wezterm.lua` (または `%USERPROFILE%\.config\wezterm\wezterm.lua`) であり、
**WSL 内の設定は一切参照されません**。

対処は次のどちらかです。

- **Windows Terminal を使い、WSL 内の WezTerm 設定は「Linux 実機や Mac に移ったとき用」として置いておく**
  (何もしなくてよい。推奨)
- **Windows 側に同等の設定を置く**。`home/.config/wezterm/wezterm.lua` を
  `%USERPROFILE%\.wezterm.lua` にコピーし、`return config` の前に WSL を既定ドメインにする行を足す:

  ```lua
  config.default_domain = 'WSL:Ubuntu-24.04'
  ```

  この場合、Windows 側のファイルは symlink ではなくコピーなので、
  `home/.config/wezterm/wezterm.lua` を更新したら手で同期する必要があります。

### 7.3 リソース制限 (任意)

WSL2 は既定でホストメモリの相当量を使いに行きます。絞りたい場合は
`%USERPROFILE%\.wslconfig` を作ります。

```ini
[wsl2]
memory=8GB
processors=4
swap=8GB
```

反映は `wsl --shutdown` の後、次回起動時です。

---

### 7.4 ssh-agent を Windows 側に一本化する (任意)

WSL 内で `ssh-agent` を起こしても鍵はメモリ上にしか無く、PC を再起動する
たびにパスフレーズの再入力が要ります。Windows 側の agent は再起動を
またいで鍵を保持するので、agent は Windows に一本化し、WSL からは
named pipe を中継して使います
(参考: [WSL2 から 1Password SSH エージェントを使う](https://dev.classmethod.jp/articles/wsl2-1password-ssh-agent/))。

WSL 側の部品は次の 3 つで、いずれもこのリポジトリが配ります。

| 部品 | 置き場所 (配布元) | 役割 |
| --- | --- | --- |
| 中継スクリプト | `home/.local/bin/wsl-ssh-agent-relay` | socat + npiperelay で `~/.ssh/agent.sock` を作る |
| user service | `home/.config/systemd/user/wsl-ssh-agent-relay.service` | 上を常駐させる (3 章の systemd が要る) |
| fish 統合 | `home/.config/fish/config.fish` の「SSH agent」節 | 生きた agent の無いシェルの `SSH_AUTH_SOCK` を中継ソケットに向ける |

`socat` は L0 (`packages/apt.txt`、5 章で入る)。Windows のユーザー名は `user.env` の
`WINDOWS_USER` に書き、`./install.sh env` が `~/.config/dotfiles/env` に書き出したものを
中継スクリプトが読みます。以下はいずれも初回のみです。

**1. npiperelay を配置する** (named pipe に触るので Windows 側に置く。
このリポジトリでは管理しない):

```bash
# WSL 内から。<winuser> は C:\Users のユーザー名 (user.env の WINDOWS_USER)
curl -LO https://github.com/jstarks/npiperelay/releases/latest/download/npiperelay_windows_amd64.zip
unzip -o npiperelay_windows_amd64.zip npiperelay.exe
mkdir -p /mnt/c/Users/<winuser>/bin
mv npiperelay.exe /mnt/c/Users/<winuser>/bin/
```

**2. agent を用意する** (どちらか片方):

- **1Password SSH agent**: 1Password の 設定 → 開発者 →
  「SSH エージェントを使用する」を有効化し、鍵を 1Password に取り込む。
  named pipe は OpenSSH と同じ `//./pipe/openssh-ssh-agent` に生える。
- **Windows OpenSSH の ssh-agent サービス**: 管理者 PowerShell で

  ```powershell
  Set-Service ssh-agent -StartupType Automatic
  Start-Service ssh-agent
  ```

  のあと、通常の PowerShell で WSL 内の鍵を登録する
  (パスフレーズを聞かれるのはこの 1 回だけ):

  ```powershell
  ssh-add \\wsl.localhost\Ubuntu-24.04\home\zenimoto\.ssh\id_ed25519
  ```

**3. service を有効にする** (`./install.sh` 後の WSL 内で)。常駐サービスなので
`install.sh` は自分では有効にせず、`post` の最後に次のコマンドを表示するだけです。

```bash
systemctl --user daemon-reload
systemctl --user enable --now wsl-ssh-agent-relay
```

**4. 確認する**:

```bash
systemctl --user status wsl-ssh-agent-relay
ssh-add -l    # Windows 側の鍵が見えれば成功
```

npiperelay が見つからない、または `WINDOWS_USER` が空のときは、中継スクリプトは
`wsl-ssh-agent-relay: ... が無いので何もしない` を出して正常終了します
(`Restart=on-failure` でも再起動ループにならないように)。

注意: `~/.ssh/config` に `IdentityAgent //./pipe/openssh-ssh-agent`
(Windows の named pipe) を書いてはいけません。WSL の ssh はこの設定を
`SSH_AUTH_SOCK` より優先し、WSL からは pipe に届かないので agent が
一切効かなくなります。書くなら中継先の `IdentityAgent ~/.ssh/agent.sock`
です (`Host *` に書くと SSH 転送された agent より常に優先される点だけ注意)。

## 8. WSL 固有のハマりどころ

- **systemd を有効にせずに進めてしまった**。
  `install.sh` 自体は systemd を使わないので、そのままで問題ありません。
  7-4 章の中継を使うときに `systemctl --user` が
  `Failed to connect to bus` などで失敗するので、その時点で 3 章を済ませてください。

- **Windows の exe が `exec format error` になる (interop が死ぬ)**。
  `cmd.exe` や `npiperelay.exe` (7-4 章) が実行できないときは、WSL interop の
  binfmt 登録が消えています (`ls /proc/sys/fs/binfmt_misc/` に `WSLInterop` が無い)。
  Ubuntu の systemd パッケージが WSL では `systemd-binfmt` を起動しない条件
  (`ConditionVirtualization=!wsl`) を付けており、WSL 側の再登録の仕込み
  (`protectBinfmt`) がその条件に阻まれて走らないため、このマシンでは
  ブートのたびに消えます。`/etc/wsl.conf` の `[boot]` で毎回登録し直します:

  ```ini
  [boot]
  systemd=true
  command = sh -c "sleep 5; echo :WSLInterop:M::MZ::/init:P > /proc/sys/fs/binfmt_misc/register"
  ```

  今のセッションで即座に直すには
  `sudo sh -c 'echo ":WSLInterop:M::MZ::/init:P" > /proc/sys/fs/binfmt_misc/register'`。

- **Windows の PATH が混ざる**。
  WSL は既定で Windows の `PATH` を継ぎ足すので、`node` や `python` が Windows 側の
  実行ファイルに解決されることがあります。切るなら `/etc/wsl.conf` に:

  ```ini
  [interop]
  appendWindowsPath = false
  ```

  ただし切ると `code .` / `explorer.exe .` / `clip.exe` が使えなくなります。
  VS Code の WSL 連携を使うなら**切らない**方が便利です。
  fish では `home/.config/fish/conf.d/00-dotfiles.fish` が `~/.local/bin` (mise のツールへの symlink を含む) を
  PATH の先頭に置いている (`fish_add_path --prepend`) ので、
  mise で入れたツールは Windows 側より優先されます。

- **`~/.bashrc` の末尾に `# dotfiles` 付きの行が増えている**。
  仕様です。`./install.sh rc` が `~/.config/dotfiles/bashrc` を読む 1 行だけを足します
  (同じ行があれば足さないので、何度実行しても増えません)。`~/.bashrc` 本体は Ubuntu 標準のまま残り、
  消すときはその 1 行を消せば素の bash に戻ります。一時的に fish に切り替えたくないときは
  `DOTFILES_NO_FISH=1 bash`。

- **ディスクが減らない**。
  WSL2 の仮想ディスク (`ext4.vhdx`) は自動で拡張されますが**自動では縮みません**。
  mise の古い版は `mise prune` で消せます (未確認)。消しても Windows 側の使用量は戻らないので、
  Windows 側の実サイズも戻したい場合は、`wsl --shutdown` の後に
  `wsl --manage Ubuntu-24.04 --set-sparse true` を試すか、`diskpart` の
  `compact vdisk` を使います (どちらも先にバックアップを取ってください)。

- **`/mnt/c` 配下での作業が遅い / git が全ファイル変更扱いになる**。
  4 章の通り、作業ディレクトリは Linux 側のホームに置いてください。

- **時計がずれる**。
  スリープ復帰後に WSL の時刻がずれ、TLS 証明書の検証や mise の取得が失敗することが
  あります。新しい WSL では自動同期されますが、起きたら
  `sudo hwclock -s`、あるいは `wsl --shutdown` で直ります。

---

## 9. 作り直し方

WSL のディストリを丸ごと捨ててやり直せるのが、実機に対する WSL の利点です。
PowerShell で:

```powershell
wsl --unregister Ubuntu-24.04     # ★ ホームディレクトリごと消える
wsl --install -d Ubuntu-24.04
```

**`--unregister` は確認なしに全データを消します。** `~/ghq` の未 push なコミットや
`~/.ssh` の鍵が消えるので、必ず先に退避してください。

Linux 側の設定だけ作り直したい場合は、WSL を消す必要はありません。

- 設定ファイルは symlink の先がリポジトリなので、`git` の履歴で戻せば即反映されます
- ツールは `home/.config/mise/config.toml` のその行に版を書いて `./install.sh tools` で戻せます (未確認)
- `~/.config/nvim` (LazyVim starter から育てたリポジトリ管理外のディレクトリ) を作り直すなら、
  退避してから `./install.sh post` で starter を取り直します
