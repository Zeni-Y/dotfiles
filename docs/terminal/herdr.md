# herdr app（herdr-core）の設定

この dotfiles では、手元のマシンで動かす GUI アプリの **[herdr app](https://herdr.dev/)** を使ってリモート（SSH 先を含む）へ接続・作業する構成を前提としています。

TUI 版の `herdr` CLI は導入・管理しておらず、このリポジトリではリモート側で `herdr app` が動かすデーモン **`herdr-core`** の設定ファイル（`home/.config/herdr-core/config.toml`）のみを配布します。

---

## 目次

1. [役割分担と仕組み](#1-役割分担と仕組み)
2. [このリポジトリの設定（`herdr-core`）](#2-このリポジトリの設定herdr-core)
3. [設定変更の反映方法](#3-設定変更の反映方法)
4. [トラブルシューティング](#4-トラブルシューティング)

---

## 1. 役割分担と仕組み

| 構成要素 | 動作場所 | 管理主体 |
| --- | --- | --- |
| **herdr app**（GUI・タブ / ペイン / ワークスペース管理・SSH 接続） | 手元のローカルマシン | ユーザー（この dotfiles の対象外） |
| **`herdr-core`** デーモン本体 | リモートマシン（Ubuntu / 共有サーバー / Docker） | `herdr app` が接続時に配置・管理 |
| **`~/.config/herdr-core/config.toml`** | リモートマシン | **この dotfiles**（`./install.sh link` でシンボリックリンク） |

`herdr app` は接続先の各マシンで `herdr-core` デーモンを起動し、ターミナルセッションは `herdr-core` が立ち上げます。

---

## 2. このリポジトリの設定（`herdr-core`）

`home/.config/herdr-core/config.toml` を `~/.config/herdr-core/config.toml` へシンボリックリンクしています。

```toml
shell = ["/bin/sh", "-c", 'PATH="$HOME/.local/bin:$PATH"; command -v fish >/dev/null && exec fish; exec "${SHELL:-/bin/sh}" -l']
```

### この設定を入れている理由

- **共有サーバーでも確実に `fish` を起動するため**  
  `herdr-core` は既定ではアカウントのログインシェルを非ログインモードで起動します。`chsh` が使えない共有サーバーではアカウントのシェルが `sh` のままになっており、非ログイン起動では `~/.profile` も `~/.bashrc` も読み込まれず `fish` に切り替わりません。
- **`~/.local/bin` の `fish` を確実に見つけるため**  
  `herdr-core` 起動時の `PATH` に `~/.local/bin`（`mise` で導入した `fish` などのリンク先）が含まれないことがあります。先頭に `$HOME/.local/bin` を明示的に追加してから `fish` を起動し、`fish` が未導入のマシンではアカウントのシェルをログインモード（`-l`）で起動するようにフォールバックしています。
- **`~` が展開されない制約への対応**  
  `shell` 配列の各要素はそのまま引数として渡され `~` が展開されないため、`/bin/sh -c` を経由して `$HOME` を展開しています。

---

## 3. 設定変更の反映方法

`home/.config/herdr-core/config.toml` はシンボリックリンクで配置されているため、編集して保存するとすぐに `~/.config/herdr-core/config.toml` に反映されます。

- **通常の変更**: 次に新しく開いたターミナルから新しい設定が適用されます（すでに開いているターミナルはそのままです）。
- **環境変数も含めて `herdr-core` を再起動したい場合**: `herdr app` の外から通常の SSH などでログインし、以下を実行します。

```bash
herdr-core server restart --fresh
```

---

## 4. トラブルシューティング

### `herdr app` で開いたターミナルが `fish` にならず `sh` / `bash` のままになる
以下を確認してください。

1. `./install.sh check` を実行し、`~/.config/herdr-core/config.toml` がリンクされていること、および `fish` が `~/.local/bin/fish` として認識されていることを確認します。
2. `herdr-core` が古い設定や環境変数を保持している場合は、通常の SSH セッションから `herdr-core server restart --fresh` を実行してから新しいターミナルを開き直してください。

### 設定を編集しても既存のターミナルに反映されない
`herdr-core` の `shell` 設定は、新しくターミナルを起動するときだけ読み込まれます。新しいタブまたはペインを開いて確認してください。
