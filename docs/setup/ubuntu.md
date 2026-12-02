# リモート接続先の Ubuntu / 共有サーバーでのセットアップ

このドキュメントでは、**SSH で接続して利用する Ubuntu（実マシン / VM / 共有サーバー）** に dotfiles を導入する手順を説明します。  
使い捨ての検証環境を使いたい場合は、[docker/debug/README.md](../../docker/debug/README.md) を参照してください。

### セットアップの基本方針

リポジトリを clone して `./install.sh` を実行すると、各ステップで処理内容を表示し、確認（`y` / `n`）を取りながら進みます。

1. **システムパッケージ（L0・root 権限が必要）**: コンパイラ・ロケール・`python3` などを `apt` で導入します。`sudo` が使えない共有サーバーでは、確認プロンプトで `n` を選んでスキップします。
2. **CLI ツール・設定・生成物（L1〜L3・root 権限不要）**: `mise` による CLI ツール導入、`home/` から `~/` へのファイル単位シンボリックリンク、Git の個人設定生成を行います。

層の分け方や設計の背景については、[README.md の「6. 仕組みとディレクトリ構成」](../../README.md#6-仕組みとディレクトリ構成) および [plans/nixless-mise-symlink-redesign.md](../../plans/nixless-mise-symlink-redesign.md) を参照してください。

### SSH まわりの方針

- **秘密鍵はリモートマシンに置きません。** さらに別のサーバーへ SSH 接続したい場合は、手元の 1Password SSH エージェントを agent forwarding で引き継ぎます（→ [5 章](#5-ssh-agent--鍵はリモートに置かない)）。GitHub との通信は HTTPS + `gh` CLI を使用するため、Git 操作に SSH agent は不要です。
- `systemd` の user service は使用していないため、`systemd` が動いていない環境でも問題ありません。

---

## 目次

1. [前提の確認](#1-前提の確認)
2. [リポジトリの配置](#2-リポジトリの配置)
3. [install.sh を実行する](#3-installsh-を実行する)
4. [日々の運用](#4-日々の運用)
5. [SSH agent — 鍵はリモートに置かない](#5-ssh-agent--鍵はリモートに置かない)
6. [トラブルシューティング](#6-トラブルシューティング)

---

## 1. 前提の確認

セットアップを始める前に、`sudo` の可否と基本コマンドの有無を確認します。

```bash
sudo -v                                  # 成功すれば root 権限あり。失敗すれば共有サーバー扱い
command -v git curl perl python3         # 共有サーバーでも大抵インストール済み
```

| 確認結果 | 進め方 |
| --- | --- |
| `sudo -v` が成功する | 3 章のステップ 1（システムパッケージ）で `y` を選択して導入します |
| `sudo -v` が失敗する（共有サーバー） | ステップ 1 は `n` でスキップします。不足しているパッケージは最後のチェックで一覧表示されます |

`./install.sh` 自体の実行には `git` と `curl`（`mise` の取得と LazyVim starter の clone）が必要です。加えて、`perl` は Codex 用の `~/.codex/AGENTS.md` 生成（`scripts/codex-agents.sh`）に、`python3` は [hiraku](../cli/hiraku.md) の実行にそれぞれ使用します。

---

## 2. リポジトリの配置

リポジトリは `ghq` の標準レイアウト（`~/ghq/github.com/<owner>/<repo>`）に配置します。clone と worktree を同じルートに集約するための構成です（詳細は [git-worktree.md 7 章](../git/git-worktree.md#7-集約派で揃える--gwq-と-herdr-を合わせる)）。

```bash
# root 権限のある初期状態の Ubuntu で git / curl が入っていない場合のみ実行
sudo apt-get update && sudo apt-get install -y git curl ca-certificates

mkdir -p ~/ghq/github.com/Zeni-Y
cd ~/ghq/github.com/Zeni-Y
git clone https://github.com/Zeni-Y/dotfiles.git
cd dotfiles
```

公開リポジトリのため、clone 時に認証は不要です。GitHub との通信はこの後も HTTPS を使用します（SSH への書き換えは行いません。理由は [github-auth.md](../git/github-auth.md) を参照）。push を行うマシンでは、次の 3 章の途中で表示される GitHub ログインの確認に `y` と答えてください。

---

## 3. install.sh を実行する

### 3-1. `user.env` の確認・編集

自分のフォークとして使う場合や設定を確認したい場合は、事前に `user.env` を開きます。

```bash
$EDITOR user.env
```

| 項目 | 用途 |
| --- | --- |
| `GIT_NAME` / `GIT_EMAIL` | `~/.config/git/local` に書き出す `user.name` / `user.email` |
| `GITHUB_USER` | `ghq.user`（`ghq get <repo>` で owner を省略したときの補完先） |

OS のユーザー名を特定の名前に揃える必要はありません（環境変数 `$HOME` をそのまま利用します）。

### 3-2. セットアップスクリプトの実行

**必ず本体のチェックアウト（`~/ghq/github.com/Zeni-Y/dotfiles`）から実行してください。**  
worktree から実行するとシンボリックリンクの参照先が worktree になってしまい、worktree 削除時にリンクがすべて切れるため、`install.sh` は worktree からの実行を自動でブロックします。

```bash
./install.sh
```

スクリプトは何度実行しても安全です。以下のステップごとに内容を表示し、確認しながら進みます。

| ステップ | サブコマンド | 処理内容 | 既定 |
| --- | --- | --- | --- |
| 1. システムパッケージ | `system` | `packages/apt*.txt` の不足をグループごとに表示し、`sudo apt-get` で導入するか確認 | `n` |
| 2. 設定ファイル | `link` | `home/` 以下を `~/` へファイル単位でシンボリックリンク（既存ファイルは `~/.local/share/dotfiles/backup/<日時>/` へ退避）。`~/.bashrc` には読み込み用の 1 行だけを追記（既存の内容は保持）。`user.env` から `~/.config/git/local` と `~/.config/dotfiles/env` を生成 | `Y` |
| 3. CLI ツール | `tools` | `mise` を `~/.local/bin` へ導入し、`~/.config/mise/config.toml` のツールをインストール。最後に GitHub ログインを行うか確認 | `Y` |
| 4. fish プラグインなど | `post` | fish プラグイン（fisher）・`gwq` の fish 統合・LazyVim starter・`~/.codex/AGENTS.md` をセットアップ | `Y` |
| 5. 状態確認 | `check` | L0 の不足や未リンクの設定ファイルを一覧表示（変更は行いません） | 自動実行 |

#### ステップ 1（システムパッケージ）のグループ一覧

| グループ | パッケージ一覧 | 内容 |
| --- | --- | --- |
| `base` | `packages/apt.txt` | `git` / `curl` / `xz-utils` / `locales` / `build-essential` / `python3` / `perl` など |
| `office` | `packages/apt-office.txt` | LibreOffice と日本語フォント（pptx を PDF 化して見た目を確認する用途） |
| `tex` | `packages/apt-tex.txt` | 日本語 LaTeX（→ [latexmk.md](../cli/latexmk.md)）。root 権限がない場合は `scripts/texlive.sh` を使用 |

> **ロケールについて**: `install.sh system` はパッケージの導入のみを行い、`locale-gen` は自動実行しません。日本語ロケールが必要な場合は `sudo locale-gen ja_JP.UTF-8 en_US.UTF-8` を手動で実行してください。

#### ステップ 3（CLI ツール）と GitHub API レート制限

`mise` はツールのバージョン解決に GitHub API を使用します。未認証だと 1 時間あたり 60 回の制限があり、約 30 個のツールを初回導入する際に制限へ達することがあります。`gh` にログイン済みであればそのトークンを自動で借用しますが、初回はまだ `gh` 自体が入っていないため、ステップ 3 の最後に GitHub ログインの確認が表示されます。ここでログインすると、制限で取得できなかったツールを自動で再インストールします。

### 3-3. シェルの切り替え

セットアップが完了したら、新しいシェルを起動します。対話 bash の起動時に `~/.config/dotfiles/bashrc` の末尾から fish へ自動切り替えされ、pure プロンプトが表示されれば完了です。

```bash
exec bash         # fish へ自動で切り替わります
```

確認プロンプトを省略して実行したい場合（再適用など）は `./install.sh -y` を使います（root 権限が必要なステップ 1 は自動でスキップされます）。Docker ビルドなど端末のない環境でも同じ動作になります。

> **動作確認状況**: 対話フローおよび `system` / `link` / `check` は仮の `HOME` で動作確認済みです。`tools`（`mise` でのツール導入）および `post` は、対話式への変更後の実機確認が未確認です。

---

## 4. 日々の運用

各ステップはサブコマンド名を指定して個別に実行できます（例: `./install.sh link`、確認プロンプトは表示されません）。普段の運用には fish の短縮入力（abbreviation）が便利です（一覧は [fish-abbr.md 3 章](../shell/fish-abbr.md#3-定義済み-abbreviation-一覧)）。

| やりたいこと | コマンド |
| --- | --- |
| 設定ファイルを編集した | 何もしなくて問題ありません（シンボリックリンクのため即反映されます） |
| `home/` にファイルを追加・削除した | `./install.sh link`（`dfi` 単体なら対話形式で全ステップ実行） |
| `user.env` を編集した | `./install.sh link` |
| `mise` にツールを追加した | `./install.sh tools` |
| ツールを更新する / 古いツールを確認する | `mu`（`mise upgrade` + `./install.sh tools`） / `mo`（`mise outdated`） |
| root 権限が必要なパッケージを追加した（`packages/`） | `./install.sh system` |
| 不足しているツールや未リンク項目を確認する | `dfc`（`$DOTFILES_DIR/install.sh check`） |

---

## 5. SSH agent — 鍵はリモートに置かない

リモートマシンに秘密鍵を配置せず、**手元の SSH エージェントを agent forwarding で持ち込む**運用にしています。秘密鍵は手元の 1Password で一元管理します（→ [github-auth.md](../git/github-auth.md#ssh-鍵-サーバーへのログイン用)）。

手元の `~/.ssh/config` で対象ホストに `ForwardAgent yes` を設定するか、接続時に `ssh -A` を指定します。リモート側で以下を実行し、手元の鍵一覧が表示されれば有効になっています。

```bash
ssh-add -l    # 手元の鍵一覧が表示されれば agent forwarding が有効
```

SSH を再接続すると転送ソケット（`SSH_AUTH_SOCK`）のパスは毎回変わりますが、`home/.config/fish/config.fish` が最新のソケットを固定パス（`~/.ssh/ssh_auth_sock`）へリンクし直すため、`herdr` 内で開きっぱなしのペインでもそのまま SSH agent を使い続けられます。

---

## 6. トラブルシューティング

### `ssh-add -l` で `Error connecting to agent` が出る
`ssh -A` を付け忘れているか、`~/.ssh/config` の `ForwardAgent yes` が対象ホストに適用されていません。また、サーバー側の `/etc/ssh/sshd_config` で `AllowAgentForwarding no` が設定されている場合もあるため、あわせて確認してください。

### `herdr` の古いペインだけ SSH agent が効かない
固定パスのシンボリックリンクが古いソケットを指しています。`herdr` の外で新しいシェルを 1 つ開くとリンクが更新されます（仕組みは `home/.config/fish/config.fish` の「SSH agent」節を参照してください）。

### `install.sh` が `worktree (...) から実行している` で止まる
仕様です。本体のチェックアウトディレクトリから実行してください。テスト目的で worktree から試したい場合のみ `--force` を付けます（ただしシンボリックリンクと `DOTFILES_DIR` の参照先が worktree に変わるため、テスト後は本体から `./install.sh link` で戻してください）。

### `退避した: ~/.xxx → ~/.local/share/dotfiles/backup/<日時>/.xxx` と表示された
`link` ステップは既存の実ファイルを上書きせず自動で退避します。また、`post` ステップでも `~/.config/fish/` 配下の管理外ファイル（古いプラグインや手動作成した関数など）を同じ場所へ退避します。退避された中身を確認し、残したい設定があれば `home/` 側へ取り込んだうえで、日時ディレクトリごと削除して問題ありません。

### 一部のツールだけ入らない（`入らなかったツールがある`）
GitHub API のレート制限（3 章参照）のほか、共有サーバーの古い glibc で動作しないバイナリが原因である可能性があります（各ツールの glibc 要件は [README.md の「7. よくあるトラブルと対処法」](../../README.md#7-よくあるトラブルと対処法) を参照してください）。`mise ls` で不足を確認し、その環境で不要なツールであればそのままスキップして問題ありません。fish の設定は存在しないコマンドを `command -q` でガードしているため、シェル自体は正常に動作します。

### `git pull` で `Permission denied (publickey)` が出る
リポジトリの remote URL が `git@github.com:`（SSH）のままになっています。HTTPS URL へ変更してください（手順は [github-auth.md](../git/github-auth.md)）。

### `git push` で `Authentication failed` が出る
そのマシンでまだ `gh auth login` を実行していません。`gh auth login` で認証を行ってください。
