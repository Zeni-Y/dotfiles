# Docker 開発環境（working）

SSH で接続して利用できる Ubuntu ベースの開発コンテナです。

手元の環境と同じ手順（`packages/apt.txt` の導入 → `./install.sh`）をイメージビルド時に組み込むため、コンテナを起動した時点で `fish` / `neovim` / `claude` などの環境がすべて揃っています。コンテナを作り直しても内部での再セットアップは不要です。

> **動作確認状況**: このドキュメントは Nix 廃止後の新しい `Dockerfile` / `Makefile` に合わせて更新しています。新構成での `make build` / `make run` は実機での動作が**未確認**です。

---

## 目次

1. [セットアップ手順](#1-セットアップ手順)
2. [日常の使い方](#2-日常の使い方)
3. [設計方針とファイル構成](#3-設計方針とファイル構成)
4. [トラブルシューティング](#4-トラブルシューティング)
5. [旧構成からの主な変更点](#5-旧構成からの主な変更点)

---

## 1. セットアップ手順

コマンドはすべて `docker/working/` ディレクトリで実行します。

### 1-1. イメージをビルドする

```bash
cd docker/working/
make build
```

`$USER_working_image` という名前のイメージが作成されます。ホストの UID / GID を `--build-arg` で引き継ぐため、マウントしたファイルの権限トラブルが起きにくくなっています。

ビルド時はリポジトリ全体をコンテナ内の `~/dotfiles` へコピーし、`./install.sh` を自動実行します（非対話実行のため、`link` → `tools` → `post` → `check` が確認なしで進みます）。所要時間は `mise` が取得するツール数に依存します（未確認）。

#### GitHub API のレート制限を避ける（`GITHUB_TOKEN`）

`mise` はツールのバージョン解決に GitHub API を使用するため、未認証だと 1 時間あたり 60 回の制限に達することがあります。ホスト側で環境変数 `GITHUB_TOKEN` を渡すと、`make build` が Docker の build secret（`--secret id=github_token,env=GITHUB_TOKEN`）経由で安全に渡します（トークンはイメージのレイヤには残りません）。

トークンを履歴やファイルに平文で残さないよう、`gh` CLI または 1Password 経由で渡してください。

```bash
# bash の場合（gh にログイン済みなら）
GITHUB_TOKEN=$(gh auth token) make build

# fish の場合
GITHUB_TOKEN=(gh auth token) make build

# 1Password から渡す場合（シェルを問わず利用可能。GITHUB_TOKEN=op://... を書いた .env.op を用意）
op run --env-file=.env.op -- make build
```

> トークンを渡さなくてもビルド自体は完走します。レート制限で取得できなかったツールがある場合は警告が表示され、イメージの作成自体はそのまま完了します。

#### ビルド時のオプション

- **ユーザー名を変更したい場合**（既定はホストの `$USER`）:
  ```bash
  make build USERNAME=zenimoto
  make run   USERNAME=zenimoto
  ```
- **Dockerfile の確認のため `./install.sh` をスキップしたい場合**:
  ```bash
  make build INSTALL_DOTFILES=0   # apt と sshd のみを組み込む
  ```

> **補足**: ビルドコンテキストはリポジトリルート（`Makefile` が `-f` 付きで `../..` を指定）ですが、`make build` を使う限り意識する必要はありません。`.git/` は `.dockerignore` で除外されるため、コンテナ内の `~/dotfiles` は worktree 判定に引っかかりません。

### 1-2. コンテナを起動する

```bash
make run
```

起動時にコンテナ名とホスト側の SSH ポート番号を対話的に尋ねられます。

```text
コンテナ名を入力してください [zenimoto_working_container]:
ホスト側 SSH ポート番号を入力してください [2222]:
```

- そのまま Enter を押すと `[...]` の既定値が使われます。すでに使用中の名前やポートがある場合は、空いている候補（`..._2` や次の空きポート）が自動で提案されます。
- 重複する名前や使用中のポートを入力した場合は、再入力を求められます。
- 対話確認を省略したい場合は、変数を指定するか `NO_PROMPT=1` を付けます。

```bash
make run SSH_PORT=3333            # ポートのみ指定
make run CONTAINER_NAME=foo       # コンテナ名のみ指定
make run NO_PROMPT=1              # 確認をすべて省略（CI 向け）
```

> 既定以外のコンテナ名やポートで起動した場合、他の `make` コマンドにも同じ変数を渡してください。
> ```bash
> make shell CONTAINER_NAME=foo
> make ssh   SSH_PORT=3333
> ```

**起動時の挙動**:
- `-d` でバックグラウンド起動し、`sshd -D` が常駐します。`--restart unless-stopped` により、ホスト再起動後も自動で復帰します。
- `--init` により `tini` が PID 1 として動作し、ゾンビプロセスの回収とシグナル転送を安全に処理します。
- ホストで `nvidia-smi` が使える環境では、`--gpus all` が自動で付与されます。
- ホストの `GITHUB_TOKEN` は `-e GITHUB_TOKEN` でコンテナへ引き継がれます（コンテナ内で `make install` する際のレート制限対策。ただし build secret と異なり `docker inspect` から参照可能な点にご注意ください）。

### 1-3. コンテナに接続する

#### SSH で接続する（推奨）

コンテナ起動時に `entrypoint.sh` が `https://github.com/$GITHUB_USER.keys`（既定: `Zeni-Y`）から公開鍵を取得し、`authorized_keys` に設定します。鍵を更新したときは GitHub 側を編集して `make restart` を実行してください。

```bash
make ssh
# または
ssh -A -p 2222 $USER@localhost
```

- GitHub との通信は HTTPS + `gh` を使用するため、公開リポジトリの `ghq get` は agent forwarding なしでも動作します。push が必要な場合はコンテナ内で一度 `gh auth login` を実行してください（→ [docs/git/github-auth.md](../../docs/git/github-auth.md)）。
- agent forwarding（`-A`）は、コンテナからさらに別のサーバーへ SSH 接続するときに使用します。
- 非対話の `ssh <host> <command>` でも `~/.local/bin` のツールが見つかるよう、`Dockerfile` で `sshd_config` に `SetEnv PATH=...` を設定しています。

#### ローカルから直接シェルに入る

```bash
make shell
```

`exit` で抜けてもコンテナ自体は停止しません。対話 bash の起動時に自動で fish に切り替わります。

---

## 2. 日常の使い方

### dotfiles の変更を反映する

リポジトリ側の設定を更新したときの反映方法は 2 通りあります。

```bash
# 方法 A: コンテナ内で ./install.sh を再実行する（高速。ベースイメージは更新しない）
make install

# 方法 B: イメージごと再ビルドして作り直す（イメージも最新化）
make build && make rm && make run
```

`make install` は既定ではイメージ内にコピーされた `/home/$USER/dotfiles` を参照します。ホストの `~/ghq`（コンテナにマウント済み）にあるチェックアウトへシンボリックリンクを切り替えたい場合は、次のように `REPO` を指定します。

```bash
make install REPO=/home/$USER/ghq/github.com/Zeni-Y/dotfiles
```

これによりホスト側での `home/` 編集がコンテナ内にも即座に反映されるようになります。

### パッケージを追加する

| 追加したいもの | 編集場所 | 反映方法 |
| --- | --- | --- |
| root 不要の CLI ツール（`mise` 管理） | `home/.config/mise/config.toml` | `make install` |
| root 権限が必要なシステムパッケージ・ライブラリ | `packages/apt.txt` | `make build` でイメージを再構築 |

一時的に試したいだけなら、コンテナ内で直接 `apt` を使うこともできます（コンテナ内ユーザーはパスワードなしの `sudo` が可能です）。

```bash
sudo apt-get update && sudo apt-get install -y <package>
```

ただしコンテナを作り直すと消えるため、常用するパッケージは `packages/apt.txt` へ追記してください。なお、C 拡張のビルドに必要な `build-essential` と `pkg-config` は `packages/apt.txt` に含まれています。

### コンテナ管理・GPU 確認

```bash
make logs       # sshd のログを表示
make restart    # コンテナを再起動（設定は維持）
make stop       # コンテナを停止
make gpu-test   # GPU の動作確認
```

---

## 3. 設計方針とファイル構成

### 設計方針

- **ベースイメージ**: `ubuntu:24.04`（PyTorch 等は pip 同梱の CUDA ランタイムを使うため、CUDA 専用ベースイメージは使用しません）
- **L0（システムパッケージ）**: ホスト環境と同じ `packages/apt.txt` を使用し、コンテナ固有で追加するのは `sudo` と `openssh-server` のみです。ロケール（`ja_JP.UTF-8` / `en_US.UTF-8`）もビルド時に生成します。
- **L1〜L3（dotfiles 本体）**: 一般ユーザーへ切り替えたうえで `./install.sh` を実行します。
- **常駐デーモンなし**: 以前の Nix 版で必要だった `nix-daemon` の起動・管理は不要になりました。
- **秘密鍵を配置しない**: SSH agent forwarding と GitHub 公開鍵取得（`authorized_keys`）を組み合わせます。
- **ユーザー名の自由度**: ホストの `$USER` を既定とし、任意のユーザー名でビルド・起動できます。

### ファイル構成

| ファイル | 役割 |
| --- | --- |
| `Dockerfile` | `ubuntu:24.04` に `packages/apt.txt` + `sudo` / `sshd` を入れ、一般ユーザーで `./install.sh` を実行 |
| `entrypoint.sh` | GitHub から `authorized_keys` を取得し、`sshd` をフォアグラウンド起動 |
| `Makefile` | `build` / `run` / `shell` / `ssh` / `install` / `logs` / `restart` / `stop` / `clean` などのタスク定義 |

---

## 4. トラブルシューティング

### `make build` の `mise` 導入で `403` / `rate limit` エラーが出る
GitHub API のレート制限（未認証は 1 時間あたり 60 回）に達しています。「1-1. イメージをビルドする」の手順に従い、`GITHUB_TOKEN` を渡してビルドし直してください。イメージを再ビルドせずに補いたい場合は、トークン付きで起動したコンテナに対して `make install` を実行します。

### SSH 経由で `~/.local/bin` のコマンドが見つからない
古いイメージで `sshd_config` の `SetEnv PATH` が入っていないか、非対話の `ssh <host> <command>` で実行しています。`make build` でイメージを作り直すか、対話シェルで接続してください。

### 旧 Nix 版イメージでのエラー（`nix-daemon` の `Connection refused` など）
現在の構成では Nix を使用していないため、このエラーは発生しません。`/nix` が残っている古いイメージを使っている場合は、`make clean` で削除してから `make build` で作り直してください。

---

## 5. 旧構成からの主な変更点

| 項目 | 旧構成（Nix 以前） | Nix 版 | 現在 |
| --- | --- | --- | --- |
| ベースイメージ | `nvidia/cuda:12.2.0-devel-ubuntu22.04` | `ubuntu:24.04` | `ubuntu:24.04` |
| SSH | `openssh-server` + ポートフォワード | SSH agent forwarding | SSH agent forwarding |
| dotfiles 管理 | なし（手動設定） | Nix Flakes + Home Manager | `packages/apt.txt` + `./install.sh`（`mise` + symlink） |
| dotfiles 適用 | イメージビルド時 | イメージビルド時（`bake-dotfiles.sh`） | イメージビルド時（`./install.sh`） |
| 再適用コマンド | — | `make switch` | `make install` |
| `entrypoint.sh` | dotfiles 自動適用 + SSH 起動 | `nix-daemon` 起動 + 鍵取得 + `sshd` | 鍵取得 + `sshd` |
| ユーザー認証 | パスワード（`chpasswd`） | sudo NOPASSWD | sudo NOPASSWD |
| 起動モード | `-itd` + SSH 接続 | `-d`（常駐）+ SSH | `-d`（常駐）+ SSH |
| `.ssh` マウント | ホストからマウント | 不要（SSH agent forwarding） | 不要（SSH agent forwarding） |
| ホームマウント | `$HOME` 全体 | `$HOME` → `/home/$USER/host` | `$HOME` → `/home/$USER/host` |
