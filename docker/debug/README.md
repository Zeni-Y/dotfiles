# Docker を使った動作確認環境（debug）

このディレクトリには、**`sudo` 権限のないユーザーで最小構成の Ubuntu コンテナ**を起動し、`./install.sh` を安全に検証するための環境が入っています。

**root 権限のない共有サーバーを再現すること**が目的です。コンテナ内のユーザーは `sudo` グループに所属しておらず、事前に導入されているパッケージも共有サーバーで一般的なもの（`git` / `curl` / `perl` / `python3` など）だけに絞っています。L0（`./install.sh system`）を使わずに、L1〜L3（`./install.sh`）だけでどこまで環境を再現できるかを確かめられます。

> **動作確認状況**: このドキュメントは Nix 廃止後の新しい `Dockerfile` / `run.sh` に合わせて更新しています。Docker 上でのビルドおよび `./install.sh` の実行は**未確認**です。

---

## 前提条件

- Docker がインストールされていること（[Docker Desktop](https://www.docker.com/products/docker-desktop/) または Docker Engine）
- コマンドはすべて **リポジトリルート** から実行してください

```bash
cd /path/to/dotfiles   # リポジトリルートへ移動
```

---

## ファイル構成

```text
docker/debug/
├── Dockerfile   Ubuntu 24.04 + 基本パッケージ + sudo 権限のないユーザー
├── run.sh       リポジトリをマウントし、GITHUB_TOKEN 付きで起動するラッパー
└── README.md    このドキュメント
```

---

## クイックスタート

ホスト側のリポジトリをマウントしてコンテナに入るのが標準の使い方です。`./docker/debug/run.sh` は、初回実行時にイメージがなければ自動でビルドします。

```bash
./docker/debug/run.sh
```

内部的には以下のコマンドを実行しています。

```bash
docker run --rm -it --init \
  -v "<リポジトリルート>:/home/zenimoto/dotfiles" \
  -e GITHUB_TOKEN="${GITHUB_TOKEN:-}" \
  dotfiles-test:<uid>-<gid>
```

| オプション | 役割 |
| --- | --- |
| `-v <リポジトリルート>:...` | ホストのリポジトリを `~/dotfiles` にマウントします（編集がそのまま反映されます） |
| `-e GITHUB_TOKEN` | ホストの `GITHUB_TOKEN` をコンテナへ引き継ぎます（`mise` の GitHub API レート制限対策） |
| `--rm -it` | 対話シェルとして起動し、終了時にコンテナを自動破棄します（コンテナ内の変更は残りません） |
| `--init` | `tini` を PID 1 として動かし、ゾンビプロセスの回収とシグナル転送を処理します |

ユーザー名は環境変数 `USERNAME` で変更できます（既定: `zenimoto`）。

### コマンドを直接指定して実行する

`run.sh` に渡した引数はそのままコンテナ内で実行されます（作業ディレクトリは `~/dotfiles`）。

```bash
./docker/debug/run.sh ./install.sh             # 共有サーバー相当の環境で一通り検証する
./docker/debug/run.sh ./install.sh link check  # 特定のステップだけを実行する
```

### イメージを手動で再ビルドする

`run.sh` は `dotfiles-test:<uid>-<gid>` イメージが存在しないときだけビルドします。`Dockerfile` を変更した場合は、イメージを削除してから `run.sh` を再実行してください。

```bash
docker rmi "dotfiles-test:$(id -u)-$(id -g)"
./docker/debug/run.sh
```

`Dockerfile` が行う処理は以下のとおりです（ビルドコンテキストは `docker/debug/` のみで、リポジトリ自体は実行時にマウントします）。

- `ubuntu:24.04` をベースイメージにする
- `curl` / `xz-utils` / `git` / `ca-certificates` / `perl` / `python3` / `locales` を導入し、`en_US.UTF-8` を生成する
- ホストと同じ UID / GID で `zenimoto` ユーザーを作成する（**`sudo` グループには入れない**）

---

## 標準的な検証フロー

```bash
# 1. ホスト側で GITHUB_TOKEN を用意する（なくても動作しますが、mise のレート制限回避に推奨）
#    トークンを履歴に残さないよう gh や 1Password から取得します
export GITHUB_TOKEN=$(gh auth token)      # bash の場合（fish なら set -x GITHUB_TOKEN (gh auth token)）

# 2. コンテナを起動する（クリーンな状態からやり直すときは一度抜けて再起動）
./docker/debug/run.sh

# --- ここからコンテナ内（~/dotfiles） ---

# 3. 共有サーバー相当として L1〜L3 を一通り実行する
./install.sh

# 4. 新しいシェルを起動して、bash から fish へ切り替わることを確認する
exec bash

# 5. 不足項目を確認する（L0 の cc / soffice / platex などが ✗ になるのが正常な結果）
./install.sh check
```

> **注意（ホストへの影響）**: コンテナ内の `~/` に張られるシンボリックリンクは、マウントしたホストのリポジトリを指します。コンテナ内で `git config --global ...` や `~/.config/` 配下の編集を行うと、**ホスト側の `home/` のファイルが書き換わります**。検証後はホスト側で `git status` を確認してください。

> **worktree をマウントした場合**: worktree の `.git` ファイルが指すホスト側パスはコンテナ内から参照できないため、コンテナ内の `git` はリポジトリとして認識しません。そのため `install.sh` の worktree ブロックには掛からず動作する想定です（未確認）。

---

## よくあるエラーと対処

### `mise` の導入時に `403` / `rate limit` が出て一部ツールが入らない
GitHub API のレート制限（未認証は 1 時間あたり 60 回）に達しています。ホスト側で `GITHUB_TOKEN` を設定してコンテナを起動し直し、`./install.sh tools post check` を再実行してください。トークンがコンテナへ届いているかは下の「`GITHUB_TOKEN` がコンテナ内で空」で確認できます。

### `fatal: detected dubious ownership in repository at '/home/zenimoto/dotfiles'`
マウントしたリポジトリの所有者とコンテナ内ユーザーの UID が一致しないときに、`git` の安全チェックで発生します。

`docker/debug/run.sh` はホストの `id -u` / `id -g` を `--build-arg` で渡し、イメージタグ（`dotfiles-test:<uid>-<gid>`）も UID / GID ごとに分けているため、**`./docker/debug/run.sh` から起動し直せば解消**します。

古いイメージを直接 `docker run` しているなどの理由で一時的に回避したい場合は、`git config --global` は使わず環境変数で渡してください（未確認）。`~/.config/git/config` はホストのリポジトリへのシンボリックリンクのため、`git config --global` を実行するとホスト側のファイルが書き換わってしまいます。

```bash
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=safe.directory GIT_CONFIG_VALUE_0=/home/zenimoto/dotfiles
```

### `GITHUB_TOKEN` がコンテナ内で空になっている
ホスト側のシェルで `export` されているか確認してください。

```bash
echo "${GITHUB_TOKEN:0:4}..."                                  # ホスト側で確認
./docker/debug/run.sh bash -c 'echo "${GITHUB_TOKEN:0:4}..."'  # コンテナ側で確認
```

### 旧 Nix 版で起きていたエラーについて
`big-lock: Permission denied` / `nix-daemon` / `home-manager ... USER: unbound variable` / `Existing file ... would be clobbered` / `does not provide attribute` などのエラーは、Nix 廃止に伴い発生しなくなりました。既存ファイルがある場合は、`link` ステップが `~/.local/share/dotfiles/backup/<日時>/` へ自動退避して続行します。

---

## Docker を使わない簡易検証（参考）

`link` や `check` の動作確認であれば、`HOME` を一時ディレクトリに差し替えることで手元の環境を汚さずに検証できます（この方法は確認済み）。`tools` や `post` はネットワーク経由でツールを導入するため、この Docker 環境（`run.sh`）で試してください。

```bash
tmp=$(mktemp -d)
HOME=$tmp ./install.sh link check
ls -la "$tmp/.config/fish"
```

worktree から試す場合は `--force` を付けます（`HOME=$tmp ./install.sh --force link check`）。
