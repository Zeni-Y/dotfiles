# Docker 開発環境

SSH でアクセスできる Ubuntu 開発コンテナ。**手元のマシンと同じ 2 段構え
(L0 の apt → `./install.sh`) をそのままイメージに焼き込む**ので、コンテナを起動した時点で
fish / neovim / claude などが揃っている。コンテナを作り直しても中でのセットアップ作業は不要。

> この README の手順は、Nix をやめた新しい Dockerfile / Makefile に合わせて書き直したもの。
> **新しい構成での `make build` / `make run` は未確認** (この改訂では docker を動かしていない)。

## 設計方針

- **ベースイメージ**: `ubuntu:24.04`（CUDA イメージ不要。PyTorch は pip 同梱の CUDA ランタイムを使用）
- **L0 (root が要るもの) は手元のマシンと同じ `packages/apt.txt`**。コンテナ固有に足すのは
  `sudo` と `openssh-server` だけ。ロケール (`ja_JP.UTF-8` / `en_US.UTF-8`) もビルド時に生成する
- **L1〜L3 は `./install.sh`**。一般ユーザーに降りてから実行し、mise でツールを入れ、
  `home/` を `~/` に symlink し、git の個人情報などを生成する
- **常駐プロセスを持たない**。Nix 版にあった `nix-daemon` の上げ下げ (ビルド時と起動時の 2 回) は無くなった。
  mise は `~/.local/share/mise` に書くだけ
- **SSH 鍵管理**: SSH agent forwarding を利用。秘密鍵はコンテナに配置しない。
  `authorized_keys` は起動時に `entrypoint.sh` が `https://github.com/<GITHUB_USER>.keys` から取得する
- **ユーザー名**: 何でもよい (既定はホストの `$USER`)。Nix 版のように `userInfo.username` と
  揃える必要は無くなった

## ファイル構成

| ファイル             | 役割                                                                       |
| -------------------- | -------------------------------------------------------------------------- |
| `Dockerfile`         | ubuntu + `packages/apt.txt` + sudo / sshd → 一般ユーザーで `./install.sh`  |
| `entrypoint.sh`      | `authorized_keys` 取得 → `sshd` 前面実行                                   |
| `Makefile`           | build / run / install / clean 等のタスク定義                               |

Nix 版にあった `bake-dotfiles.sh` (ビルド時に `nix-daemon` を上げて Home Manager を適用する) は
不要になったので消した。

## セットアップ手順

### イメージビルド

```bash
cd docker/working/
make build
```

`$USER_working_image` という名前のイメージが作成される。`--build-arg` でホストの UID/GID を引き継ぐため、マウントしたファイルの権限問題が起きない。

ビルドはリポジトリ全体を `~/dotfiles` に COPY し、その中の `./install.sh` を実行する
(link → rc → env → tools → post → check)。所要時間は mise が取ってくるツールの量次第 (未確認)。
2 回目以降は Docker のレイヤキャッシュが効くが、リポジトリのどこかを触ると COPY 以降の
レイヤ (= `./install.sh` 全体) が作り直される。

#### `GITHUB_TOKEN` (build secret)

mise は版の解決に GitHub API を叩く。未認証だと 1 時間 60 回までで、ツールが 30 個あると
初回のビルドで使い切ることがある。**環境変数 `GITHUB_TOKEN` があれば、`make build` が
build secret (`--secret id=github_token,env=GITHUB_TOKEN`) として渡す**。
secret はその `RUN` の間だけ `/run/secrets/github_token` に見え、イメージの層には残らない。

トークンを平文でシェルの履歴やファイルに残さないよう、`gh` にログイン済みならそこから借りるか、
1Password から渡す (`GITHUB_TOKEN=op://...` を 1 行書いた `.env.op` を用意しておく):

```fish
GITHUB_TOKEN=(gh auth token) make build       # fish
op run --env-file=.env.op -- make build       # 1Password から (シェルを問わない)
```

bash なら 1 行目は `GITHUB_TOKEN=$(gh auth token) make build`。

トークンが無くてもビルドは進む。回数制限に当たったツールは入らず、
`install.sh` は `入らなかったツールがある` と警告して先へ進む (イメージは作られる)。

#### dotfiles を飛ばして素早く回す

Dockerfile 自体をいじっていて素早く回したいときは、`./install.sh` を飛ばせる:

```bash
make build INSTALL_DOTFILES=0   # apt と sshd だけ。fish などは入らない
```

ビルドコンテキストはリポジトリルート（`Makefile` が `-f` 付きで `../..` を渡す）。
`./install.sh` をイメージの中で実行するためで、`make build` を使う限り意識しなくてよい。
`.git/` は `.dockerignore` で除いているので、イメージ内の `~/dotfiles` は git リポジトリではない
(そのため `install.sh` の「worktree からは実行しない」判定にも掛からない)。

コンテナ内のユーザー名は既定でホストの `$USER` を引き継ぐ。変えたいときは `USERNAME` を明示する:

```bash
make build USERNAME=zenimoto
make run   USERNAME=zenimoto
```

### コンテナ起動

```bash
make run
```

`make run` はコンテナ名とホスト側 SSH ポートを対話的に尋ねる。

```
コンテナ名を入力してください [zenimoto_working_container]:
ホスト側 SSH ポート番号を入力してください [2222]:
```

- そのまま Enter を押すと `[...]` の既定値を使う。既定値が既に使われている場合は、
  空いている候補（`..._2`、次の空きポート）が既定値として提示される
- 入力した名前が既存コンテナ（停止中も含む）と重複する場合、または入力したポートが
  既に LISTEN 中の場合は、その旨を表示して入力し直しを求める
- 尋ねずに起動したいときは値を明示するか `NO_PROMPT=1` を付ける:

```bash
make run SSH_PORT=3333            # ポートは尋ねない
make run CONTAINER_NAME=foo       # 名前は尋ねない
make run NO_PROMPT=1              # 何も尋ねない（CI などの非対話環境向け）
```

既定以外の名前 / ポートで起動したコンテナを操作するときは、`shell` / `ssh` / `stop` /
`rm` / `install` / `logs` / `restart` にも同じ変数を渡す:

```bash
make shell CONTAINER_NAME=foo
make ssh   SSH_PORT=3333
```

`-d` でバックグラウンド起動し、`sshd -D` が常駐するため、ホスト側から **いつでも SSH 接続できる状態が維持される**。`--restart unless-stopped` を付けているので Docker / ホスト再起動後も自動復帰する。

`--init` を付けているので PID 1 は tini になり、`sshd` はその子として動く。SSH セッションが残すゾンビプロセスの刈り取りと、`docker stop` のシグナル転送を tini に任せられる。

GPU は `nvidia-smi` がホストにある場合のみ `--gpus all` が自動付与される。

`make run` はホストの `GITHUB_TOKEN` を `-e GITHUB_TOKEN` でコンテナに引き継ぐ
(コンテナ内で `make install` したときの mise の回数制限対策)。こちらは build secret と違い、
`docker inspect` でコンテナの環境変数として見える点に注意。

### コンテナに入る

bash で直接入る（`exit` してもコンテナは停止しない）:

```bash
make shell
```

対話 bash は `~/.config/dotfiles/bashrc` の末尾で fish に `exec` する。

### dotfiles の更新

**セットアップ作業は不要**。ツールも設定もイメージに焼き込んであるので、
`make run` した時点で fish / neovim / claude などが使える。

リポジトリを更新したときの反映方法は 2 通り:

```bash
# A. コンテナ内のリポジトリから ./install.sh を再実行する（速い。イメージは古いまま）
make install

# B. イメージごと作り直す（イメージも最新になる）
make build && make rm && make run
```

`make install` はイメージに COPY した `/home/$USER/dotfiles` を使う。
COPY したものなのでホストの編集は追わない。ホストの `~/ghq` (コンテナにマウントされている) の
チェックアウトに symlink を張り替えたいときは:

```bash
make install REPO=/home/$USER/ghq/github.com/Zeni-Y/dotfiles-nix
```

こうすると `~/` の symlink がホストのチェックアウトを指すので、ホストで `home/` を編集すれば
コンテナにも即反映される。

### パッケージを足したいとき

| 足したいもの | 置き場所 | 反映 |
| --- | --- | --- |
| root 不要の CLI (mise で入るもの) | `home/.config/mise/config.toml` | `make install` |
| root が要るもの (システムライブラリ・ヘッダなど) | `packages/apt.txt` | `make build` (イメージを作り直す) |

その場しのぎなら apt で直接入れてもよい (コンテナのユーザーは passwordless sudo):

```bash
sudo apt-get update && sudo apt-get install -y <package>
```

apt で入れたものはコンテナを作り直すと消えるので、常用するなら `packages/apt.txt` に移すこと。

C 拡張のビルドに要る `build-essential` / `pkg-config` は `packages/apt.txt` に入っている。

### SSH 接続

`authorized_keys` はコンテナ起動時に `entrypoint.sh` が
`https://github.com/$GITHUB_USER.keys` から取得する（既定 `GITHUB_USER=Zeni-Y`）。
鍵を足したり消したりしたときは GitHub 側で編集して `make restart` すればよい。
`./install.sh` を飛ばしたイメージ (`INSTALL_DOTFILES=0`) でも SSH では入れる。

agent forwarding 付きでログイン:

```bash
make ssh
# または
ssh -A -p 2222 $USER@localhost
```

GitHub との git 通信は https + `gh` なので、agent forwarding が無くても (`make shell` で入っても)
公開リポジトリの `ghq get` は通る。push するならコンテナ内で 1 回 `gh auth login` する
(→ [docs/git/github-auth.md](../../docs/git/github-auth.md))。agent forwarding はコンテナから
さらに別のサーバーへ ssh するときに使う。

`ssh <host> <command>` (非対話) では `~/.bashrc` の末尾まで届かず、sshd 既定の PATH に
`~/.local/bin` (mise のツールへの symlink) が入っていない。Dockerfile が `sshd_config` に `SetEnv PATH=...` を足して補っている。

### ログ確認 / 再起動

```bash
make logs       # sshd のログを追跡
make restart    # 再起動（コンテナ設定は維持）
make stop       # 停止
```

### GPU 動作確認

```bash
make gpu-test
```

## トラブルシューティング

### `make build` が mise の段で `403` / `rate limit` で落ちる、ツールが一部入らない

GitHub API の回数制限 (未認証は 1 時間 60 回)。`GITHUB_TOKEN` を付けてビルドし直す
(上の「`GITHUB_TOKEN` (build secret)」)。コンテナを作り直さずに済ませたいなら、
トークン付きで起動したコンテナで `make install`。

### `~/.local/bin` にあるはずのコマンドが ssh 越しに見つからない

古いイメージで `SetEnv PATH` が入っていないか、`ssh <host> <command>` の形で非対話に呼んでいる。
`make build` で作り直すか、対話シェルで入る。

### Nix 版のイメージで起きていたこと

`cannot connect to socket at '/nix/var/nix/daemon-socket/socket': Connection refused` など
`nix-daemon` まわりのエラーは、Nix をやめたので起きない。古いイメージ (`/nix` が入っているもの) を
使っている場合は `make clean` してから `make build` で作り直す。

## 主な変更点（旧構成からの移行）

| 項目            | 旧 (Nix 以前)                          | Nix 版                             | 現在                               |
| --------------- | -------------------------------------- | ---------------------------------- | ---------------------------------- |
| ベースイメージ  | `nvidia/cuda:12.2.0-devel-ubuntu22.04` | `ubuntu:24.04`                     | `ubuntu:24.04`                     |
| SSH             | openssh-server + ポートフォワード      | SSH agent forwarding               | SSH agent forwarding               |
| dotfiles        | なし（手動設定）                       | Nix Flakes + Home Manager          | `packages/apt.txt` + `./install.sh` (mise + symlink) |
| dotfiles 適用   | イメージビルド時                       | イメージビルド時 (`bake-dotfiles.sh`) | イメージビルド時 (`./install.sh`) |
| 再適用          | —                                      | `make switch`                      | `make install`                     |
| entrypoint.sh   | dotfiles 自動適用 + SSH 起動           | `nix-daemon` 起動 + 鍵取得 + sshd  | 鍵取得 + sshd                      |
| ユーザー認証    | パスワード (`chpasswd`)                | sudo NOPASSWD（パスワードなし）    | sudo NOPASSWD（パスワードなし）    |
| 起動モード      | `-itd` (デタッチ) + SSH 接続           | `-d` (バックグラウンド常駐) + SSH  | `-d` (バックグラウンド常駐) + SSH  |
| `.ssh` マウント | ホストからマウント                     | 不要（SSH agent forwarding）       | 不要（SSH agent forwarding）       |
| ホームマウント  | `$HOME` 全体                           | `$HOME` → `/home/$USER/host`       | `$HOME` → `/home/$USER/host`       |
