# Docker を使った動作確認

このディレクトリには **sudo の無いユーザーで素の Ubuntu コンテナ** を立ち上げて、
`./install.sh` を実機さながらに試すための環境が含まれています。

> **root の無い共有サーバーを再現する箱**です。ユーザーは sudo グループに入っておらず、
> apt で入っているのは共有サーバーに大抵あるもの (`git` / `curl` / `perl` / `python3` など) だけ。
> L0 (`scripts/system.sh`) を使わずに、L1〜L3 (`./install.sh`) だけでどこまで再現できるかを確かめます。
> 層の分け方は [plans/nixless-mise-symlink-redesign.md](../../plans/nixless-mise-symlink-redesign.md)。

> Nix 版の debug コンテナは「passwordless sudo 付きで `scripts/setup.sh` (Nix のインストール) を試す」
> ものでしたが、Nix をやめたので目的が変わりました。

> この README の手順は新しい Dockerfile / `run.sh` に合わせて書き直したもので、
> **docker でのビルドと `./install.sh` の実行は未確認** です。

---

## 前提

- Docker がインストールされていること ([Docker Desktop](https://www.docker.com/products/docker-desktop/) または Docker Engine)
- コマンドはすべて **リポジトリルート** から実行します

```bash
cd /path/to/dotfiles   # リポジトリルートに移動
```

---

## ファイル構成

```
docker/debug/
├── Dockerfile   素の Ubuntu 24.04 + 共有サーバーに大抵あるもの + sudo の無いユーザー
├── run.sh       リポジトリをマウントし、GITHUB_TOKEN つきで起動するラッパー
└── README.md    このファイル
```

---

## クイックスタート

ホスト側のリポジトリをマウントしてコンテナに入るのが標準ワークフローです。
`docker/debug/run.sh` は初回呼び出し時にイメージが無ければ自動でビルドします。

```bash
./docker/debug/run.sh
```

これは内部的に以下を実行しています:

```bash
docker run --rm -it --init \
  -v "<リポジトリルート>:/home/zenimoto/dotfiles" \
  -e GITHUB_TOKEN="${GITHUB_TOKEN:-}" \
  dotfiles-test:<uid>-<gid>
```

| 設定 | 内容 |
|---|---|
| `-v <リポジトリルート>:...` | ホストのリポジトリを `~/dotfiles` にマウント。編集はそのまま反映される |
| `-e GITHUB_TOKEN` | ホストの `GITHUB_TOKEN` をコンテナにそのまま引き継ぐ (mise の API 回数制限対策) |
| `--rm -it` | 終了時にコンテナを破棄、対話シェルとして起動。`~/` に入れたものは抜ければすべて消える |
| `--init` | tini を PID 1 に置き、ゾンビプロセスの刈り取りとシグナル転送を任せる |

ユーザー名は `USERNAME` 環境変数で変えられます (既定 `zenimoto`)。

### 別コマンドを直接実行する

`run.sh` の引数はそのままコンテナに渡されます (作業ディレクトリは `~/dotfiles`)。

```bash
./docker/debug/run.sh ./install.sh                 # 共有サーバー相当の環境で一通り入れる
./docker/debug/run.sh ./install.sh link env check  # 手順を選んで実行
```

### イメージを手動でビルドし直す

`run.sh` はイメージ `dotfiles-test:<uid>-<gid>` が無いときだけビルドします。
Dockerfile を変えたら、イメージを消してから `run.sh` を呼び直します。

```bash
docker rmi "dotfiles-test:$(id -u)-$(id -g)"
./docker/debug/run.sh
```

Dockerfile が行うのは以下だけです:

- Ubuntu 24.04 をベースにする
- `curl` / `xz-utils` / `git` / `ca-certificates` / `perl` / `python3` / `locales` を入れ、`en_US.UTF-8` を生成する
- ホストと同じ UID/GID で `zenimoto` ユーザーを作る (**sudo グループには入れない**)

ビルドコンテキストは `docker/debug/` だけです (リポジトリはイメージに入れず、起動時にマウントする)。

---

## 典型的な検証フロー

```bash
# 1. ホスト側でトークンを用意する (無くても進むが、mise の回数制限に当たりやすい)。
#    平文で打たず、gh か 1Password から渡す
export GITHUB_TOKEN=$(gh auth token)      # bash。fish なら set -x GITHUB_TOKEN (gh auth token)

# 2. コンテナに入る (クリーンな状態から試したいときは
#    一度コンテナを抜けて起動し直す)
./docker/debug/run.sh

# --- ここから先はコンテナ内 (~/dotfiles) ---

# 3. L1〜L3 を一通り入れる
./install.sh

# 4. 新しいシェルに切り替える。bash が fish に exec すれば成功
exec bash

# 5. 欠けているものを確認する。L0 (cc / socat / soffice / platex など) は
#    この箱には入らないので ✗ になるのが正しい
./install.sh check
```

> **注意**: `~/` の symlink はマウントしたホストのリポジトリを指します。
> コンテナ内で `git config --global ...` を打ったり、`~/.config/` 以下の設定を編集したりすると、
> **ホストの `home/` 以下のファイルが書き換わります**。終わったらホスト側で `git status` を確認してください。

> ホストで worktree をマウントした場合、worktree の `.git` (ファイル) が指すホストのパスは
> コンテナから見えないので、コンテナ内の git はリポジトリとして認識しません。
> そのため `install.sh` の「worktree からは実行しない」判定にも掛からず、そのまま動くはずです (未確認)。

---

## よくあるエラーと対処

### mise の段で `403` / `rate limit` が出る、ツールが一部入らない

GitHub API の回数制限 (未認証は 1 時間 60 回)。`GITHUB_TOKEN` を渡して起動し直し、
`./install.sh tools post check` を流し直します。トークンがコンテナに届いているかは下の
「`GITHUB_TOKEN` がコンテナ内で空」で確かめます。

### `fatal: detected dubious ownership in repository at '/home/zenimoto/dotfiles'`

マウントしたリポジトリの所有者がホスト側 UID で、コンテナ内ユーザーの
UID と一致しないと git の所有者チェックに引っかかる。

`docker/debug/run.sh` がホストの `id -u` / `id -g` を build-arg で渡し、
イメージタグ (`dotfiles-test:<uid>-<gid>`) も UID/GID 単位で
分離しているので、**`./docker/debug/run.sh` で起動し直せば解消**する。

それでも残る (古いイメージを `docker run` で直接呼んでいる等) 場合の緊急回避は、
設定ファイルに書かず環境変数で渡す (未確認)。`git config --global --add safe.directory ...` は
使わない。`~/.config/git/config` はマウントしたホストのリポジトリへの symlink なので、
ホストのファイルが書き換わる。

```bash
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=safe.directory GIT_CONFIG_VALUE_0=/home/zenimoto/dotfiles
```

### `GITHUB_TOKEN` がコンテナ内で空

ホスト側のシェルで `export` されているか確認してください。

```bash
echo "${GITHUB_TOKEN:0:4}..."   # ホスト側
./docker/debug/run.sh bash -c 'echo "${GITHUB_TOKEN:0:4}..."'
```

### Nix 版のエラー

`big-lock: Permission denied` / `nix-daemon` / `home-manager ... USER: unbound variable` /
`Existing file ... would be clobbered` / `does not provide attribute` などは、Nix をやめたので起きません。
`Existing file ... would be clobbered` に当たる状況は、今は `link` が実ファイルを
`~/.local/share/dotfiles/backup/<日時>/` に退避して止まらずに進みます。

---

## Docker を使わない確認方法 (参考)

`link` / `rc` / `env` / `check` は、`HOME` を一時ディレクトリに向ければ手元のマシンを汚さずに試せます
(この方法で確認済み)。`tools` と `post` はネットワークからツールを取ってくるので、
試すならこの箱 (`run.sh`) の中で行います。

```bash
tmp=$(mktemp -d)
HOME=$tmp ./install.sh link rc env check
ls -la "$tmp/.config/fish"
```

worktree から試すときは `--force` を付けます (`HOME=$tmp ./install.sh --force link rc env check`)。
