# 環境変数と秘密情報を 1Password + direnv で管理する

API キー・トークン・DB パスワードなどの秘密情報を、**平文の `.env` ファイルとしてディスクに置かない**ための運用ガイドです。

秘密情報の実体は 1Password の vault に保管し、リポジトリには `op://Vault/Item/field` という**参照先だけ**を書いた `.env.op` を配置します。ディレクトリ移動時（`direnv`）またはコマンド実行時（`op run`）にのみ実際の値へ解決し、プロセスの環境変数として渡します。

| 役割 | 保持するもの | 実体 |
| --- | --- | --- |
| 保管 | 秘密情報そのもの | 1Password の vault |
| 参照 | `KEY=op://Vault/Item/field` | リポジトリ内の `.env.op`（コミット可） |
| 注入 | プロセスの環境変数 | `direnv` の `use op` または `op run` |

### 関連ファイル

| パス | 役割 |
| --- | --- |
| `home/.config/mise/config.toml` | 1Password CLI（`op` / `1password`）と `direnv` の導入 |
| `home/.config/fish/conf.d/abbr.fish` | `opsi` / `opw` / `opr` の短縮入力 |
| `home/.config/direnv/direnvrc` | `direnv` の stdlib に `use_op` を追加（→ `~/.config/direnv/direnvrc`） |
| `home/.config/git/ignore` | 全リポジトリ共通の `.gitignore` で平文の `.env` 系を除外（→ `~/.config/git/ignore`） |

---

## 目次

1. [この構成を採用する理由](#1-この構成を採用する理由)
2. [全体像](#2-全体像)
3. [セットアップ](#3-セットアップ)
4. [使い方](#4-使い方)
5. [Git にコミットしてよいファイル](#5-git-にコミットしてよいファイル)
6. [`use op` の内部処理](#6-use-op-の内部処理)
7. [トラブルシューティング](#7-トラブルシューティング)
8. [参考リンク](#8-参考リンク)

---

## 1. この構成を採用する理由

平文の `.env` をディスクに置く運用には、次のような漏えいリスクがあります。

- `git add -A` などで誤ってコミットしてしまう（履歴から完全に消すのは手間がかかる）
- バックアップや同期ツール、エディタ共有機能に意図せず含まれる
- ホームディレクトリを読めるプロセス（外部 CLI やエージェントなど）から読み取られる

1Password へ集約すると、**ディスク上に平文が残らない**・**失効や共有を 1Password 側で管理できる**・**別マシンでも同じ参照ファイルで再現できる**という 3 つの利点が得られます。`.env.op` は値そのものを含まないためリポジトリへコミットでき、「どの項目を用意すればよいか」のドキュメントも兼ねられます。

---

## 2. 全体像

```text
1Password vault
  └─ Item: OpenAI  ├─ field: credential  ← 秘密情報の実体

        ▲ op read / op inject（op CLI が取得）
        │
リポジトリ                       シェル / プロセス
  .env.op   ── use op ──▶  OPENAI_API_KEY=sk-...   （direnv が cd 時に注入）
  .envrc                    ▲
  （どちらもコミット可）     └── op run --env-file=.env.op -- <cmd> でも同様に利用可能
```

ディスク上に保存されるのは `.env.op`（参照先のみ）と `.envrc` だけです。実際の値はファイルへ書き出しません。

---

## 3. セットアップ

### 3-1. `op` コマンドの確認

`op`（1Password CLI）は `home/.config/mise/config.toml`（`1password = "latest"`）に含まれているため、`./install.sh` を済ませていれば導入されています。

```fish
op --version
```

入っていない場合は、本体のチェックアウトから `./install.sh tools` を実行し、`mise ls 1password` で状態を確認してください（`mise` による導入自体は未確認）。

### 3-2. アカウント登録とサインイン

初回のみ 1Password アカウントを登録します。サインインアドレス・メールアドレス・**Secret Key**（1Password アプリの「アカウント」→「セットアップ用のコード / 秘密鍵」）・マスターパスワードの入力が求められます。

```fish
op account add --address my.1password.com --email <you@example.com>
```

登録後は、利用時にサインインしてセッションを開始します。fish では `op signin` が fish 用の `set -gx ...` を出力するため、`eval` ではなく `source` に渡してください。

```fish
op signin | source     # 短縮入力: opsi
op whoami              # 短縮入力: opw（サインイン確認）
```

- Linux 環境（デスクトップアプリ連携なし）では、セッションは**最終操作から 30 分**で切れます。切れた場合は再度 `opsi` を実行してください。
- 未サインインの状態で `direnv` の `use op` が走ると、`use op: 解決できなかった` と表示されて変数は空のままになります。先に `opsi` でサインインしてください。

### 3-3. 動作確認

```fish
op read "op://Private/OpenAI/credential"
```

値が 1 行返ってくればセットアップ完了です。

---

## 4. 使い方

### 4-1. 1Password にアイテムを作成する

1Password アプリ（GUI）で作成するのが手軽ですが、CLI からも作成できます。

```fish
op item create --category "API Credential" --title OpenAI \
    --vault Private credential=sk-xxxxxxxx
```

参照パス（`op://...`）は、GUI で項目を右クリック →「秘密の参照をコピー」で取得できます。CLI から確認する場合は以下を実行します。

```fish
op item get OpenAI --vault Private --format json | jq -r '.fields[].reference'
```

### 4-2. `.env.op` を作成する（コミット対象）

```bash
# .env.op — 参照のみ。秘密値は含まれないためコミット可
OPENAI_API_KEY=op://Private/OpenAI/credential
DATABASE_URL="op://Private/MyApp/database url"   # 空白を含む場合は引用符で囲む
# STRIPE_KEY=op://Private/Stripe/api key         # 先頭が # の行はコメント
```

- 書式は `KEY=op://Vault/Item[/Section]/field` です（先頭に `export ` を付けても動作します）。
- 参照名に**空白が含まれる場合は `"` で囲んでください**（1Password 側の仕様です。`use op` は囲みを外して読み込むため、どちらでも動作します）。
- 使用できる文字は英数字・`-`・`_`・`.`・空白です。それ以外の文字を含む項目は、名前ではなくアイテム ID で指定します。
- この書式は `op run --env-file` と互換性があるため、同じ `.env.op` を両方で使い回せます。

### 4-3. `.envrc` から読み込む

プロジェクトルートに `.envrc` を作成します。

```bash
# .envrc
use op          # 既定では .env.op を読み込む。別名なら `use op .env.op.dev`
```

初回および `.envrc` 変更時は `direnv allow` を実行します。

```fish
direnv allow
```

そのディレクトリに `cd` すると自動で環境変数が注入されます。

```text
direnv: loading .envrc
direnv: using op
direnv: 1Password から 2 件読み込んだ (.env.op)
```

`.env.op` を編集すると、`watch_file` により自動で再読み込みされます。秘密でない環境変数と併用することも可能です。

```bash
# .envrc
use op
dotenv_if_exists .env.local   # 秘密でないローカル設定（ポート番号など）
```

> プロジェクト固有のツールバージョン管理には `mise` の `mise.toml` を使用してください（旧 Nix 版で使っていた `use flake` は現在使用していません）。

### 4-4. `direnv` を使わずに渡す方法

CI や `docker compose` など `direnv` が効かない場面では、`op` コマンドを直接使います。

| やりたいこと | コマンド |
| --- | --- |
| 1 コマンドだけ環境変数付きで実行する | `op run --env-file=.env.op -- <cmd>`（短縮入力: `opr`） |
| 値を 1 つだけ取得する | `op read "op://Private/OpenAI/credential"` |
| 設定ファイルのテンプレートを埋める | `op inject -i config.tmpl -o config.yaml` |

`op run` は子プロセスのみに環境変数を渡し、標準出力に秘密値が出力された場合は自動でマスクします。

**ファイルパスしか受け付けないツールで、どうしても平文の `.env` が必要な場合**は、実行時だけ一時生成して直後に削除してください（`op inject` の出力ファイル権限は既定で `0600` です）。

```fish
op inject -i .env.op -o .env; and docker compose up; rm -f .env
```

---

## 5. Git にコミットしてよいファイル

| ファイル | コミット | 理由 |
| --- | --- | --- |
| `.env.op` | する | 参照パスのみで秘密値を含まないため。必要項目のドキュメントも兼ねる |
| `.envrc` | する | `use op` の呼び出しのみのため |
| `.env` / `.env.local` | しない | 平文の秘密情報。`home/.config/git/ignore` で全リポジトリ共通除外済み |
| `.envrc.local` | しない | 個人用のローカル上書き設定。同じく共通除外済み |

共通 `.gitignore` は `.env` と `.env.*` を除外したうえで、`.env.op` / `.env.example` / `.env.sample` だけを否定パターンで許可しています。プロジェクト側の `.gitignore` に `.env*` がある場合は `.env.op` も無視されるため、必要に応じて `!.env.op` を追記してください。

> **注記**: vault 名やアイテム名は `.env.op` を通じてリポジトリに残ります。認証情報そのものではありませんが、公開リポジトリに書きたくない名称（非公開プロジェクト名など）は避けて命名してください。

---

## 6. `use op` の内部処理

`home/.config/direnv/direnvrc`（→ `~/.config/direnv/direnvrc`）で定義している `use_op` 関数が `use op` として呼ばれます。処理の流れは以下の 3 ステップです。

1. `.env.op` を 1 行ずつ読み込み、`KEY` と `op://` 参照へ分解する
2. 参照をまとめたテンプレートを作成し、**`op inject` を 1 回だけ**実行する
3. 取得した値を `export "KEY=値"` で環境変数へ設定する

### 設計上の配慮

- **`op read` を項目ごとに呼び出さない**: `direnv` はディレクトリ移動のたびに `.envrc` を評価するため、参照数だけプロセスを起動すると体感速度が低下します。
- **`eval` を使用しない**: `eval "$(op inject ...)"` 形式は、値に `"` や `` ` ``、`$(...)` が含まれると破損や意図しないコマンド実行の原因になります。変数経由で安全に `export` しています。
- **平文をディスクへ書かない**: 一時ファイルを作らずパイプ経由で処理しています。

---

## 7. トラブルシューティング

### 未サインイン時に環境変数が空のままになる
`use op` は失敗を赤字で表示しますが、`.envrc` の評価自体は継続するため変数が未設定のまま進みます。`opsi`（`op signin | source`）でサインインしてから `direnv reload` を実行してください。

### セッションが 30 分で切れる
Linux でデスクトップアプリ連携がない場合の 1Password CLI の仕様です。切れた際は `opsi` で再サインインしてください。

### 改行を含む秘密情報（SSH 秘密鍵や証明書など）を扱いたい
`use op` は 1 行 1 値の対応付けのため、改行を含む値には対応していません。そのような値は `.envrc` に直接記述してください。

```bash
export TLS_KEY="$(op read 'op://Private/MyApp/private key')"
```

### ディレクトリに入っても変数が読み込まれない
`direnv allow` の実行忘れが原因であることが多いです。`.envrc` を編集した際も再度 `direnv allow` が必要です。

### Docker コンテナや CI で使いたい
デスクトップアプリも対話的なマスターパスワード入力もない環境では、1Password の**サービスアカウント**を作成し、`OP_SERVICE_ACCOUNT_TOKEN` を CI のシークレットとして渡します（※トークン自体が強力な認証情報になるため、個人の開発マシンには置かないでください）。

### `.env.op` の一部が間違っていると全部読み込まれない
`op inject` でまとめて解決しているため、1 件でも解決できない参照があると全体が失敗します。`op read "<参照>"` で個別に確認してください。

---

## 8. 参考リンク

- [1Password CLI: Get started](https://www.1password.dev/cli/get-started/)
- [op run — 環境変数への読み込み](https://www.1password.dev/cli/secrets-environment-variables/)
- [op inject のリファレンス](https://www.1password.dev/cli/reference/commands/inject/)
- [秘密の参照 (`op://`) の書式](https://www.1password.dev/cli/secret-reference-syntax/)
- GitHub 認証と SSH 鍵の運用: [git/github-auth.md](../git/github-auth.md)
