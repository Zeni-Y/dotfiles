# GitHub との通信は https + gh の認証にする

GitHub との clone / fetch / push は **https** で行い、認証は `gh` に任せる。
`home/.config/git/config` (→ `~/.config/git/config`) で `gh auth git-credential` を
credential helper にしているので、マシンごとに 1 回 `gh auth login` すれば push まで通る。

- **公開リポジトリ**は認証無しで clone できる。鍵も token も要らない。
- **private リポジトリと push** は gh の token を使う。
- **コミットへの署名 (gpg / ssh) はしない。**
- **ssh 鍵** (1Password の agent) は、サーバーへの ssh ログインと agent forwarding にだけ使う。
  GitHub との通信には使わない。

`git config ghq.user` (`user.env` の `GITHUB_USER` から `./install.sh env` が
`~/.config/git/local` に書き出す) も設定しているので、`ghq get <repo>` と owner を省略しても
自分の owner 名で補完される。

## なぜ ssh に一本化するのをやめたか

以前は `url."git@github.com:".insteadOf = https://github.com/` で、GitHub との通信を
すべて ssh に書き換えていた。秘密鍵を 1Password に置けば Linux 側に鍵も token も置かずに済む、
という理由だった。運用してみると、次の場面で処理が止まった。

- **agent の無い文脈で、公開リポジトリの clone まで失敗する。** GitHub の ssh は公開リポジトリでも
  認証が要る。nvim の初回起動 (lazy.nvim がプラグインを clone)、`docker exec` で入ったコンテナ、
  cron などで `Permission denied (publickey)` になる。
- **鍵を使うたびに 1Password の確認が挟まる。** fetch や pull のたびに承認を待つことになる。
- **回避策が積み上がる。** `GIT_CONFIG_GLOBAL=/dev/null` を付けて clone する、などの例外を
  あちこちに書く必要があった。

https + gh なら、公開リポジトリは何もしなくても取れる。認証が要る操作だけ token を使う。

## マシンごとにやること

```bash
gh auth login --hostname github.com --git-protocol https
gh auth status    # Logged in to github.com ... と出れば済み
```

`gh auth login` は対話式で、表示されたコードを手元のブラウザで入力する。
GUI の無いサーバーでも、コードを手元で入力すればよい。

Docker のビルドや CI など対話できない場面では、環境変数で token を渡す。
`gh` は `GH_TOKEN` / `GITHUB_TOKEN` があればそれを使う。
値はファイルに書かず、1Password から渡す (→ [secrets/1password-direnv.md](../secrets/1password-direnv.md))。

## 既存の clone の remote が `git@github.com:` のままのとき

ssh の URL で clone したリポジトリは、remote が `git@github.com:...` のまま残る。
agent があれば今まで通り動くが、無い環境では失敗するので https に直す。fish で ghq 配下をまとめて直す:

```fish
for r in (ghq list -p)
    set -l u (git -C $r remote get-url origin 2>/dev/null); or continue
    string match -q 'git@github.com:*' -- $u; or continue
    git -C $r remote set-url origin (string replace 'git@github.com:' 'https://github.com/' -- $u)
    echo "$r → "(git -C $r remote get-url origin)
end
```

1 つだけなら `git remote set-url origin https://github.com/<owner>/<repo>.git`。

## ssh 鍵 (サーバーへのログイン用)

鍵は 1Password の vault に 1 組だけ置き、サーバーへの ssh ログインに使う。
マシンのタイプによって、agent への繋ぎ方だけが変わる。

| マシンのタイプ | やること |
| --- | --- |
| GUI がある (Windows / Mac / Linux デスクトップ) | 1Password アプリを入れ、設定で「SSH エージェントを使用」を有効にする |
| WSL2 | 上に加えて Windows 側の agent への中継が要る。`home/.local/bin/wsl-ssh-agent-relay` と user service が担当する (→ [setup/wsl2.md 7-4 章](../setup/wsl2.md#74-ssh-agent-を-windows-側に一本化する-任意)) |
| リモートの Ubuntu (GUI 無し) | 1Password は入れない。さらに先のサーバーへ ssh するなら、手元から **agent forwarding** で持ち込む。リモートに秘密鍵は置かない (→ [setup/ubuntu.md 5 章](../setup/ubuntu.md#5-ssh-agent--鍵はリモートに置かない)) |
