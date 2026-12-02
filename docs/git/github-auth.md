# GitHub 認証と SSH 鍵の運用方針

この dotfiles では、GitHub との通信（`clone` / `fetch` / `push`）に **HTTPS** を使用し、認証は `gh` CLI に任せる構成にしています。

`home/.config/git/config`（→ `~/.config/git/config`）で `gh auth git-credential` を credential helper に設定しているため、マシンごとに 1 回 `gh auth login` を実行するだけで `push` まで利用できます。

### 運用ルールのまとめ

- **公開リポジトリ**: 認証なしで `clone` できます（SSH 鍵もトークンも不要）。
- **private リポジトリ・`push`**: `gh` CLI のトークンで認証します。
- **コミット署名（GPG / SSH）**: 行いません。
- **SSH 鍵（1Password SSH エージェント）**: サーバーへの SSH ログインと agent forwarding 専用として使用し、GitHub との通信には使いません。

また、`user.env` の `GITHUB_USER` から `./install.sh link` が `~/.config/git/local` へ `ghq.user` を書き出すため、`ghq get <repo>` のように owner 名を省略しても自分のアカウントとして補完されます。

---

## マシンごとの初回設定

`push` や private リポジトリへのアクセスが必要なマシンで、1 回だけ以下を実行してください。

```bash
gh auth login --hostname github.com --git-protocol https
gh auth status    # "Logged in to github.com ..." と表示されれば完了
```

`gh auth login` は対話形式で進み、表示されたワンタイムコードを手元のブラウザに入力して認証します。GUI のないリモートサーバーでも、手元のブラウザからそのまま認証できます。

Docker ビルドや CI など対話操作ができない環境では、環境変数 `GH_TOKEN` または `GITHUB_TOKEN` を渡してください。トークンを平文ファイルに保存せず、1Password から渡す運用を推奨しています（→ [secrets/1password-direnv.md](../secrets/1password-direnv.md)）。

---

## 既存の clone の remote URL が `git@github.com:` のままの場合

過去に SSH URL で clone したリポジトリは、remote が `git@github.com:...` のまま残っています。SSH agent がない環境では通信に失敗するため、HTTPS URL へ変更してください。

### `ghq` 配下のリポジトリを一括で変換する（fish）

```fish
for r in (ghq list -p)
    set -l u (git -C $r remote get-url origin 2>/dev/null); or continue
    string match -q 'git@github.com:*' -- $u; or continue
    git -C $r remote set-url origin (string replace 'git@github.com:' 'https://github.com/' -- $u)
    echo "$r → "(git -C $r remote get-url origin)
end
```

### 個別に変換する

```bash
git remote set-url origin https://github.com/<owner>/<repo>.git
```

---

## SSH 鍵 (サーバーへのログイン用)

サーバーログイン用の SSH 鍵は 1Password の vault に 1 組だけ保管し、マシンの役割に応じてエージェントへの接続方法を使い分けます。

| マシンの種類 | 必要な設定 |
| --- | --- |
| 手元のマシン（GUI あり） | 1Password デスクトップアプリを導入し、設定で「SSH エージェントを使用」を有効にします（手元のマシンの設定はこのリポジトリの対象外です） |
| リモートの Ubuntu（GUI なし） | リモートに秘密鍵や 1Password アプリは置きません。さらに別のサーバーへ SSH する場合は、手元から **agent forwarding** で引き継ぎます（→ [setup/ubuntu.md 5 章](../setup/ubuntu.md#5-ssh-agent--鍵はリモートに置かない)） |

---

## なぜ SSH に一本化する方針をやめたのか

以前は `url."git@github.com:".insteadOf = https://github.com/` を設定し、GitHub との通信をすべて SSH へ書き換えていました（秘密鍵を 1Password に集約すれば Linux 側に認証情報を置かずに済むため）。しかし、実際の運用では以下の課題がありました。

- **SSH agent のない文脈で公開リポジトリの clone まで失敗する**: GitHub の SSH 通信は公開リポジトリでも認証が必要です。Neovim の初回起動時（`lazy.nvim` によるプラグイン取得）、`docker exec` で入ったコンテナ、cron などで `Permission denied (publickey)` が発生しました。
- **操作のたびに 1Password の承認が挟まる**: `fetch` や `pull` のたびに手元で承認を待つ手間がかかりました。
- **例外的な回避策が増える**: `GIT_CONFIG_GLOBAL=/dev/null` を付けて clone するなど、場当たり的な対処があちこちに必要になりました。

HTTPS + `gh` であれば、公開リポジトリは認証なしで取得でき、認証が必要な操作だけ `gh` のトークンを使う自然な運用になります。
