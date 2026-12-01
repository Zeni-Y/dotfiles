# herdr — 使い方とライフサイクル

ターミナルマルチプレクサとして [herdr](https://herdr.dev/) を使っています
(以前の tmux / zellij の置き換え)。本体は mise が入れ (`home/.config/mise/config.toml`)、
設定は `home/.config/herdr/config.toml` に書きます。`./install.sh link` がこれを
`~/.config/herdr/config.toml` に symlink するので、リポジトリを編集すればそのまま herdr が読むファイルになります。

> このドキュメントは herdr **0.7.5** 時点の挙動をもとに書いています。
> `herdr --default-config` / `herdr <subcommand> --help` が一次情報です。

---

## 目次

1. [herdr の考え方](#1-herdr-の考え方)
2. [用語と階層](#2-用語と階層)
3. [起動・デタッチ・終了 (ランタイムのライフサイクル)](#3-起動デタッチ終了-ランタイムのライフサイクル)
4. [基本操作 (キーバインド)](#4-基本操作-キーバインド)
5. [ペインの操作 (分割・スクロール・コピー)](#5-ペインの操作-分割スクロールコピー)
6. [このリポジトリの設定](#6-このリポジトリの設定)
7. [設定変更のライフサイクル](#7-設定変更のライフサイクル)
8. [CLI から操作する](#8-cli-から操作する)
9. [ハマりどころ](#9-ハマりどころ)

---

## 1. herdr の考え方

tmux と同じく **サーバ / クライアント型**です。ターミナル (WezTerm など) を閉じても
サーバ側にセッションが残り、後から `herdr` で繋ぎ直せます。

tmux との一番の違いは、**セッションの永続化・復元が本体機能**である点です。
tmux でいう `resurrect` / `continuum` 相当が組み込みなので、プラグインを入れる必要が
ありません。さらに AI コーディングエージェント (Claude Code など) のペインを
検出してサイドバーに状態表示する、という方向に振った作りになっています。

```
WezTerm (アウターターミナル)
└── herdr クライアント        ← 表示と入力だけを担当。閉じても中身は死なない
      │  (Unix socket: ~/.config/herdr/herdr.sock)
      └── herdr サーバ         ← ペインの PTY・スクロールバック・レイアウトを保持
            └── fish / nvim / claude ...
```

---

## 2. 用語と階層

| 階層 | 説明 | tmux で言うと |
| --- | --- | --- |
| **session** | サーバが保持する最上位の単位。既定は `default`。`--session <name>` で複数持てる | session |
| **workspace** (= space) | プロジェクト / 作業単位。サイドバーに一覧が出る。それぞれ cwd と git ブランチを持つ | (相当なし。近いのは session) |
| **tab** | workspace の中のタブ。上部のタブバーに並ぶ | window |
| **pane** | tab を分割した端末 1 つ | pane |
| **agent** | ペインの中で動いている AI エージェントとして検出されたもの。サイドバーに状態が出る | (相当なし) |
| **worktree** | git worktree を切って、それ専用の workspace として開く機能 | (相当なし) |

サイドバー (左) に workspace と agent の一覧、上部にタブバーが出ます。
サイドバーの開閉は `prefix+b`。

---

## 3. 起動・デタッチ・終了 (ランタイムのライフサイクル)

```
herdr                    # サーバが無ければ起動し、クライアントとしてアタッチ
  │
  ├─ prefix+q            # デタッチ。サーバとペインの中身はそのまま残る
  │                      #   → ターミナルを閉じたり SSH が切れても同じ状態
  ├─ herdr               # 再アタッチ (同じ画面が戻る)
  │
  ├─ herdr session list  # セッションの一覧と状態
  ├─ herdr session stop <name>    # セッションのプロセスを止める
  ├─ herdr session delete <name>  # 停止済みセッションを消す
  └─ herdr server stop   # サーバごと止める (全ペイン終了)
```

| やりたいこと | コマンド |
| --- | --- |
| 起動 / 再アタッチ | `herdr` (短縮入力 `hd`) |
| 名前付きセッション | `herdr --session work` / `herdr session attach work` |
| セッション一覧 | `herdr session list` |
| クライアント / サーバの状態 | `herdr status` |
| リモートのサーバに SSH 越しに繋ぐ | `herdr --remote <ssh-target>` |
| サーバを使わず単体で動かす (退避用) | `herdr --no-session` |

`hd` は `home/.config/fish/conf.d/abbr.fish` で定義している fish の abbreviation で、
Space か Enter で `herdr` に展開されます。`hd session list` のように
続けて打てるのは alias と同じですが、履歴には展開後の `herdr ...` が残ります
([fish-abbr.md](../shell/fish-abbr.md) 2 章)。対話シェル専用なので
シェルスクリプト中では効きません (スクリプトからは `herdr` と書いてください)。

### 再起動をまたぐ復元

`session.resume_agents_on_restore = true` (このリポジトリで有効) にしていると、
サーバ再起動後に **公式インテグレーションを入れたエージェントのペイン**が、
元の会話セッションに復帰します。ペインの中身そのもの (シェルの履歴やスクロールバック)
は既定では再起動をまたぎません (`experimental.pane_history` が該当機能ですが既定 off)。

---

## 4. 基本操作 (キーバインド)

**prefix は `Ctrl-q`** (herdr 既定は `Ctrl-b`)。
以下はすべて「prefix を押してから」のキーです。
一覧は起動後 **`prefix+?`** でいつでも出せます。
prefix の選定理由とトレードオフは [9 章](#9-ハマりどころ) を参照。

### タブ

| 操作 | キー |
| --- | --- |
| **新しいタブを作る** | `prefix+c` (既定では名前を聞かれる) |
| 次のタブ / 前のタブ | `prefix+n` / `prefix+p` |
| 番号でタブを選ぶ | `prefix+1` … `prefix+9` |
| タブ名を変更 | `prefix+Shift+t` |
| タブを閉じる | `prefix+Shift+x` |

> 新規タブ作成時の名前入力が煩わしければ、`home/.config/herdr/config.toml` の `[ui]` に
> `prompt_new_tab_name = false` を足すと即座に自動生成名で作られます。

### workspace (プロジェクト単位)

| 操作 | キー |
| --- | --- |
| **新しい workspace を作る** | `prefix+Shift+n` |
| workspace を一覧から選ぶ | `prefix+w` |
| workspace 名を変更 | `prefix+Shift+w` |
| workspace を閉じる | `prefix+Shift+d` (既定では確認あり) |
| git worktree を切って開く | `prefix+Shift+g` |
| ナビゲートモード (上下で workspace, hjkl でペイン) | `prefix+g` |

### ペイン

分割・移動・スクロール・コピーは項目が多いので [5 章](#5-ペインの操作-分割スクロールコピー)
にまとめました。

新しいペイン・タブ・workspace の cwd は `terminal.new_cwd = "follow"` により
**元のペインのカレントディレクトリを引き継ぎます** (tmux の
`split-window -c "#{pane_current_path}"` 相当)。

### その他

| 操作 | キー |
| --- | --- |
| キーバインドのヘルプ | `prefix+?` |
| 設定画面 | `prefix+s` |
| サイドバーの開閉 | `prefix+b` |
| 設定ファイルの再読み込み | `prefix+Shift+r` |
| デタッチ | `prefix+q` |
| 通知の発生元を開く | `prefix+o` |

---

## 5. ペインの操作 (分割・スクロール・コピー)

タブの中を分割した端末 1 つがペインです。以下のキーはすべて prefix (`Ctrl-q`) を
押してからです。

### 分割・移動・整理

| 操作 | キー | 備考 |
| --- | --- | --- |
| 縦分割 (右に開く) | `prefix+v` | 設定キー名は `split_vertical` |
| 横分割 (下に開く) | `prefix+-` | 設定キー名は `split_horizontal` |
| 左 / 下 / 上 / 右のペインへ移動 | `prefix+h` / `prefix+j` / `prefix+k` / `prefix+l` | |
| 次 / 前のペインへ巡回 | `prefix+Tab` / `prefix+Shift+Tab` | |
| ペインを入れ替える | `prefix+Shift+h/j/k/l` | `swap_pane_*`。`herdr --default-config` にも `prefix+?` の一覧にも出てこない隠れ既定。右クリックメニューの「Swap with focused pane」と同じ |
| ペインをズーム (全画面トグル) | `prefix+z` | |
| リサイズモードに入る | `prefix+r` | 下記 |
| ペインを閉じる | `prefix+x` | |
| ペイン名を変更 | `prefix+Shift+p` | |
| ナビゲートモード | `prefix+g` | 上下で workspace、`hjkl` でペイン |

リサイズモード (`prefix+r`) に入るとステータス行が `RESIZE` に変わり、`h` / `l` で幅、
`j` / `k` で高さを変えられます。`Esc` か `Enter` で抜けます。

`ui.mouse_capture = true` (既定) なのでマウスでも操作できます。ペインの境界をドラッグ
してリサイズ、右クリックでコンテキストメニュー (Split right / Split down / Close pane /
Swap with focused pane など) が出ます。

### スクロールとコピー

| やりたいこと | 方法 |
| --- | --- |
| 少し遡る | マウスホイール (1 ノッチ `ui.mouse_scroll_lines` = 3 行) |
| キーボードで遡る・コピーする | `prefix+[` で **copy mode** に入る |
| 全部まとめて読む・検索する | `prefix+e` でスクロールバックを `$EDITOR` で開く |
| マウスで選択してコピー | ドラッグ (copy mode に入らずコピーされる。`ui.copy_on_select = true`) |

`prefix+e` は `$EDITOR` を使うので、この構成では nvim が開きます
(`home/.config/fish/conf.d/00-dotfiles.fish` が `EDITOR=nvim` を設定)。

**copy mode (`prefix+[`) のキー:**

| 操作 | キー |
| --- | --- |
| カーソル移動 | `h` `j` `k` `l` |
| 単語単位で移動 | `w` / `b` / `e` |
| 段落単位で移動 | `{` / `}` |
| 行頭 / 行末 | `0` / `^` / `$` (`Home` / `End` も可) |
| **半画面 上 / 下** | `Ctrl-u` / `Ctrl-d` |
| **1 画面 上 / 下** | `Ctrl-b` / `Ctrl-f` (`PageUp` / `PageDown` も可) |
| **スクロールバックの先頭 / 末尾へ** | `g` / `G` |
| 検索 (前方 / 後方) | `/` / `?` |
| 次 / 前のマッチ | `n` / `N` |
| 選択開始 (文字単位 / 行単位) | `v` または `Space` / `V` |
| コピーして抜ける | `y` または `Enter` |
| コピーせずに抜ける | `q` または `Esc` |

検索はクエリに大文字が含まれない限り大文字小文字を無視します。

`hjkl` は 1 行ずつのカーソル移動なので、**長い出力を遡るのは `Ctrl-u` / `Ctrl-b` /
`g` の役目**です。ステータス行のヒント (`h/j/k/l w/b/e { } move …`) にはページング系が
出てこないので気づきにくいところです。

`Ctrl-b` がページアップとして使えるのは、この構成の prefix が `Ctrl-q` だからです。
herdr 既定の `Ctrl-b` を prefix にしていると prefix モードに食われて使えません
(英語版 [docs/keyboard/](https://herdr.dev/docs/keyboard/) に明記されています)。

**copy mode が効かないケース**は [9 章](#9-ハマりどころ) を参照。フルスクリーン TUI の
ペインではスクロールバック自体が存在しません。

### CLI から

スクリプトやエージェントからは socket API 経由でも操作できます ([8 章](#8-cli-から操作する))。
ペインの中では `$HERDR_PANE_ID` が設定されているので、それを渡します。

```bash
herdr pane split --current --direction down --ratio 0.3
herdr pane read "$HERDR_PANE_ID" --lines 200     # スクロールバックを読む
herdr pane run "$HERDR_PANE_ID" cargo test       # ペインでコマンドを実行
herdr pane current                               # 現在のペインの情報 (scroll 位置も出る)
```

---

## 6. このリポジトリの設定

`home/.config/herdr/config.toml` を直接書いています (Nix 版では `home/herdr.nix` から生成していた)。

| 設定 | 値 | 意図 |
| --- | --- | --- |
| `onboarding` | `false` | 設定はこのファイルで持つのでウィザードを通さない |
| `terminal.default_shell` | `"fish"` | PATH 引き。`~/.local/bin` (mise の fish への symlink がある) が PATH の先頭にあるので mise の fish が選ばれる。共有サーバで mise の fish が入らなかった場合はシステムの fish に落ちる |
| `terminal.new_cwd` | `"follow"` | 新規ペイン / タブが元の cwd を引き継ぐ |
| `keys.prefix` | `"ctrl+q"` | 既定の `ctrl+b` (fish の backward-char) とも `ctrl+t` (fzf) とも衝突しないキー |
| `theme.name` | `"catppuccin"` | WezTerm (Catppuccin Mocha) と揃える |
| `session.resume_agents_on_restore` | `true` | サーバ再起動後にエージェントのセッションを再開 |
| `ui.sidebar.agents.rows_by_agent.claude` | `[["state_icon","workspace","tab"], ["terminal_title_stripped"]]` | サイドバーの 2 行目に Claude の会話名を出す (下記) |
| `experimental.kitty_graphics` | `true` | ペイン内で Kitty graphics protocol の画像を描く。外側の WezTerm 側にも `enable_kitty_graphics = true` (`home/.config/wezterm/wezterm.lua`) が要る |

ペイン移動や分割のキーは herdr 既定がすでに prefix-first の vi 風なので上書きしていません。

### herdr app (GUI) のターミナル: `herdr-core`

herdr app は各マシン (SSH 先を含む) で `herdr-core` というデーモンを動かし、ターミナルはそれが起動します。
設定は上の TUI 用とは別の `home/.config/herdr-core/config.toml` です。

| 設定 | 意図 |
| --- | --- |
| `shell = ["/bin/sh", "-c", "PATH=\"$HOME/.local/bin:$PATH\"; … exec fish; …"]` | 既定ではアカウントのシェルを非ログインで起動する。共有サーバーはアカウントのシェルが `sh` なので rc が読まれず、fish に切り替わらない。`~/.local/bin` を PATH に足して fish を直接起動する。fish が無ければアカウントのシェルをログインで起動する |

変更は次に作るターミナルから効きます。コアが取り込んだ環境変数を読み直させたいときは、
herdr の外の普通の SSH ログインで `herdr-core server restart --fresh` を実行します。

### サイドバーのエージェント行

既定の `ui.sidebar.agents.rows` は
`[["state_icon", "workspace", "tab"], ["agent"]]` で、2 行目は常に `claude` です。
同じリポジトリで複数の Claude Code を並行させると 1 行目の workspace
(= ディレクトリ名) まで同じになり、サイドバーからは区別できません。

Claude Code は会話の要約をターミナルタイトルとして送っているので、
2 行目をそのタイトルに差し替えています。herdr 側の持ち物は
`herdr agent list` の JSON で見えます。

```console
$ herdr agent list | jq -r '.result.agents[] | "\(.agent)\t\(.terminal_title_stripped)"'
claude  twitter api environment variables
claude  Understand meaning of -I flag in file listings
```

| トークン | 中身 |
| --- | --- |
| `terminal_title` | 状態記号つきのタイトル (`✳ ...`) |
| `terminal_title_stripped` | 記号を除いたタイトル ← これを使っている |

`rows` (全エージェント共通) ではなく `rows_by_agent.claude` にしているのは、
ターミナルタイトルを送らないエージェントで 2 行目が空欄になるのを避けるためです。
使えるトークンの全量は `herdr --default-config` の `[ui.sidebar.agents]` 節にあります
(`$name` 形式でペインのメタデータも参照できる)。

設定できる項目の全量は次で確認できます。

```bash
herdr --default-config          # 既定値つきのコメント入りテンプレート
herdr config check              # 今の config.toml を検証 (不明キーを教えてくれる)
```

---

## 7. 設定変更のライフサイクル

```
home/.config/herdr/config.toml を編集
  │   (~/.config/herdr/config.toml はこのファイルへの symlink なので、保存した時点で herdr から見える)
  │
  ├─ 不明キーが無いか確認: herdr config check (abbr: hdc)
  └─ 動いているサーバに読ませる: prefix+Shift+r もしくは
     herdr server reload-config
```

Nix 版では `home-manager switch` の onChange フックが `herdr server reload-config` を
自動で呼んでいましたが、今は switch が無いので**再読み込みは手で行います**。

キーバインドやテーマなど大半は reload で反映されます。
`ui.sidebar_start_collapsed` のように **次回起動時に効く**ものもあるので、
効かないときは一度デタッチしてサーバを再起動 (`herdr server stop` → `herdr`) します。

GUI の設定画面 (`prefix+s`) から変更した場合の挙動は**未確認**です。
`~/.config/herdr/config.toml` は書き込めるリポジトリ内のファイルへの symlink なので、
herdr がその場で書き換えればリポジトリの `home/.config/herdr/config.toml` に差分が出ます
(コメントが消える可能性もある)。symlink を実ファイルで置き換える書き方をすると、
リポジトリとの繋がりが切れて `./install.sh check` に `張られていない` と出ます。
どちらにしても、設定変更は `home/.config/herdr/config.toml` を直接編集するのが確実です。

---

## 8. CLI から操作する

herdr は動作中サーバをソケット API 経由で操作する CLI を持っています。
スクリプトや AI エージェントから「タブを開く」「ペインにコマンドを流す」ができます。

```bash
herdr tab list
herdr tab create --cwd ~/ghq/github.com/Zeni-Y/dotfiles --label build --focus
herdr pane split --current --direction down --ratio 0.3
herdr pane run "$HERDR_PANE_ID" cargo test     # ペインでコマンドを実行
herdr pane read "$HERDR_PANE_ID"               # ペインの出力を読む
herdr workspace create --cwd ~/ghq/some-repo --label some-repo --focus
herdr worktree create --branch feature/x --base main --focus
herdr agent list                               # 検出されたエージェントの状態
```

サブコマンドの一覧は `herdr --help`、各コマンドの引数は
`herdr <group> <command> --help` で確認できます。

**`--current` を受け付けるのは一部のコマンドだけ**です。`pane split` / `focus` /
`zoom` / `swap` / `resize` / `layout` / `current` は受け付けますが、
`pane read` / `run` / `get` / `close` / `move` / `rename` は位置引数の `<PANE_ID>` が必須で、
`--current` と書くと `pane_not_found` になります。ペインの中では
`$HERDR_PANE_ID` / `$HERDR_TAB_ID` / `$HERDR_WORKSPACE_ID` が設定されているので
それを渡すのが確実です。

### エージェント連携 (任意)

`herdr integration install claude` のように入れると、エージェント側に hook を置いて
「作業中 / 入力待ち / 完了」をサイドバーに出せます。

```bash
herdr integration status          # 各エージェントのインストール状況
herdr integration install claude  # ~/.claude/hooks/herdr-agent-state.sh を置く
```

ただし **置き先 (`~/.claude/hooks/` など) はリポジトリの管理外**なので、
マシンを作り直すと消えます。恒久的に使うなら、置かれたファイルを
`home/.claude/hooks/herdr-agent-state.sh` としてリポジトリに移し、`./install.sh link` で
symlink させるのが筋です (hook の登録先の `~/.claude/settings.json` は Claude Code 自身が
書き換えるので管理外のまま。未確認)。

---

## 9. ハマりどころ

- **`herdr update` は使わない**。herdr の実体は mise が入れたバイナリ
  (`~/.local/share/mise/installs/herdr/<版>/`) で、版は mise が管理しています。
  自己更新で中身を差し替えると `mise ls` の表示と実体がずれます
  (Claude Code の自己更新を `DISABLE_AUTOUPDATER` で止めているのと同じ理由)。上げるときは:
  ```bash
  mise upgrade herdr && ./install.sh tools   # abbr の mu は全ツールで同じことをする
  ```
  `herdr channel set preview` も同じ理由で使いません (mise 経由で preview を入れられるかは未確認)。
- **タブバーの位置は設定できない** (0.7.5 では常に上)。tmux の
  `status-position top` に相当する `ui.tab_bar_position` というキーは存在せず、
  書いてもサーバは無視して `herdr config check` が
  `unknown config key ui.tab_bar_position; ignoring key` を出します
  (以前このリポジトリでも書いていて無視されていたため削除しました)。
  タブバーまわりで今使えるのは `ui.hide_tab_bar_when_single_tab` です。
  **設定を足したら `herdr config check` で不明キーが無いか確認する**のが確実です。
- **SSH agent forwarding がペインの中で死ぬ** (`ssh-add -L` →
  `Error connecting to agent: No such file or directory`)。herdr サーバは
  起動時の環境変数を保持し続けるため、SSH を張り直して転送ソケット
  (`/tmp/ssh-XXXX/agent.NNN`) のパスが変わっても、ペインの `SSH_AUTH_SOCK` は
  消えた古いソケットを指したままになります。tmux の `update-environment` に
  相当する機能は 0.7.5 にはありません (`--default-config` /
  [docs/configuration](https://herdr.dev/docs/configuration/) / CLI ヘルプで確認。
  `herdr pane split --env` で新規ペイン 1 個に手動で渡せるだけで、
  サーバ側の環境を後から書き換える API もありません)。
  このリポジトリでは `home/.config/fish/config.fish` の「SSH agent」節で対策済みです:
  herdr の外のシェルが生きているソケットを固定パス `~/.ssh/ssh_auth_sock` に
  symlink し、herdr 内のペインは常にその固定パスを見ます。
  SSH を張り直せば、既存ペインも (fish が symlink 経由で届くので)
  開き直し不要で復活します。対策適用前から開いているペインだけは
  古い値を直接持っているので、`set -gx SSH_AUTH_SOCK ~/.ssh/ssh_auth_sock`
  を打つか開き直してください。
- **herdr のペインの中から `herdr` を起動できない**。`experimental.allow_nested`
  が既定で `false` のため。ネストしたいときだけ明示的に有効化します。
- **設定画面 (`prefix+s`) の変更がリポジトリとどう噛み合うかは未確認** (上記 7 章)。
  設定は `home/.config/herdr/config.toml` を直接編集する。
- **フルスクリーン TUI のペインは copy mode で遡れない**。代替スクリーン
  (alternate screen) を使うアプリはスクロールバックを持たないので、`prefix+[` に
  入っても今表示されている 1 画面ぶんしか動けません。**Claude Code は
  `/tui default` に切り替えると遡れるようになります** (`/tui <default|fullscreen>`)。
  普通の fish のペインなら最初から効くので、まずそちらで切り分けると早いです。
- **copy mode に入ってもペインのプロセスは止まらない**。新しい出力が来ると表示は
  最下部に追従します (履歴に入っている間は位置を保持)。これは仕様で、
  [herdrdev/herdr#680](https://github.com/herdrdev/herdr/issues/680) は
  `expected-behavior` として not planned で閉じられています。出力が流れ続けるペインを
  落ち着いて読むなら `prefix+e` で nvim に落とすのが確実です。
- **日本語ドキュメントは英語版より内容が古い**。たとえば
  [ja/docs/keyboard/](https://herdr.dev/ja/docs/keyboard/) の copy mode の説明には
  `PageUp` / `PageDown` / `Ctrl-b` / `Ctrl-f` / `Ctrl-u` / `Ctrl-d` が載っていませんが、
  英語版 [docs/keyboard/](https://herdr.dev/docs/keyboard/) には載っており実際に動きます。
  キーの一次情報は英語版か `prefix+?` を見てください。
- **バージョンチェックのために herdr.dev へ通信する** (`update.version_check` /
  `update.manifest_check` が既定 `true`)。オフライン環境や外部通信を切りたい場合は
  `home/.config/herdr/config.toml` に次を足します。
  ```toml
  [update]
  version_check = false
  manifest_check = false
  ```
- **prefix はペインの中のアプリより先に herdr が食う**。つまり prefix に選んだキーは
  シェルやエディタで使えなくなります。この構成でのキーごとの衝突状況は次のとおりです。

  | 候補 | 衝突するもの | 判定 |
  | --- | --- | --- |
  | `ctrl+b` (herdr 既定) | fish / readline の `backward-char` (1 文字戻る) | 常用キーなので不採用 |
  | `ctrl+t` (旧設定) | fzf のシェル統合 (`bind ctrl-t fzf-file-widget` — ファイルをあいまい検索して挿入) | 常用するので不採用 |
  | `ctrl+j` | fzf の `down` (候補を下へ)、LazyVim の `<C-j>` (下のウィンドウへ)、readline の `accept-line` (= Enter) | 常用キーが 3 つ潰れるので不採用 |
  | **`ctrl+q` (採用)** | fzf の `abort`、Neovim の挿入/コマンドラインモードの `CTRL-Q`、readline の `quoted-insert`、端末のフロー制御 (XON) | いずれも代替あり |

  `ctrl+q` を選んだ場合の代替手段:
  - fzf を閉じる → `Ctrl-c` / `Ctrl-g` / `Esc`
  - Neovim → ノーマルモードの `CTRL-Q` はそもそも未使用
    (`:help index` に "not used, or used for terminal control flow")。
    挿入 / コマンドラインモードの literal 入力は `Ctrl-v` で代替できる
  - bash の quoted-insert → `Ctrl-v`
  - XON (`Ctrl-s` で止めた出力の再開) → herdr クライアントは raw モードで
    入力を読むためフロー制御は効いておらず、そもそも `Ctrl-s` で止まりません

  `Ctrl-r` (履歴)、`Ctrl-alt-f` / `Ctrl-alt-l` / `Ctrl-alt-s` (fzf.fish)、
  `Ctrl-t` (fzf のファイル挿入) はすべてそのまま使えます。
  なお **WezTerm 側の leader が `Ctrl-w`** (`home/.config/wezterm/wezterm.lua`) である点は別の話として
  残っています。leader に割り当てたキーバインドが 1 つも無くても WezTerm は
  `Ctrl-w` を leader 起動として消費するため、ペインの中の Neovim で
  ウィンドウ操作の `<C-w>` が効きません (LazyVim は `<C-h/j/k/l>` を用意しているので
  移動は困りません)。気になるなら `home/.config/wezterm/wezterm.lua` の `config.leader` を変えてください。
- **ログの場所**: `~/.config/herdr/herdr.log` (加えて `herdr-client.log` /
  `herdr-server.log`)。挙動がおかしいときはここを見ます。
