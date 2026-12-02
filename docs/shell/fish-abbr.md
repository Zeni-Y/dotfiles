# fish の補完と短縮入力 (abbreviation)

「コマンドのオプション候補を出す」「よく使うコマンドを短く打つ」の 2 つを
このリポジトリでどう解決しているかをまとめます。

fish の設定はすべて `home/.config/fish/` にあり、`./install.sh link` が
`~/.config/fish/` へファイル単位で symlink します。

| ファイル (配布元は `home/` 以下) | 中身 |
| --- | --- |
| `~/.config/fish/conf.d/00-dotfiles.fish` | PATH (`~/.local/bin`。mise のツールもここへの symlink) と環境変数。対話・非対話の両方で効く |
| `~/.config/fish/conf.d/abbr.fish` | 短縮入力 (この資料の 3 章) |
| `~/.config/fish/config.fish` | alias・fzf / zoxide / direnv / gwq の統合・SSH agent |
| `~/.config/fish/functions/*.fish` | `dev` / `ghq-path` などの関数 (4 章) |
| `~/.config/fish/fish_plugins` | fisher で入れるプラグインの一覧 (`./install.sh post` が `fisher update`) |

---

## 目次

1. [補完はほぼ何もしなくても効く](#1-補完はほぼ何もしなくても効く)
2. [abbreviation を alias より優先する理由](#2-abbreviation-を-alias-より優先する理由)
3. [定義済み abbreviation 一覧](#3-定義済み-abbreviation-一覧)
4. [abbr ではなく関数にしているもの](#4-abbr-ではなく関数にしているもの)
5. [追加・変更のしかた](#5-追加変更のしかた)
6. [注意点](#6-注意点)

---

## 1. 補完はほぼ何もしなくても効く

`<Tab>` を押したときのオプション候補は、主に次の供給源から来ます。
いずれもこのリポジトリで個別に設定を書いているわけではありません。

| 供給源 | 対象 | 実体 |
| --- | --- | --- |
| fish 内蔵 | git, ssh, systemctl など約 1000 コマンド | fish 本体に同梱。git はブランチ名や各オプションの説明まで出る |
| man ページからの生成 | man ページを持つその他のコマンド | fish の `fish_update_completions` が man から機械生成し `~/.local/share/fish/generated_completions/` に置く (Nix 版では Home Manager が代わりに生成していた。今は fish に任せていて、初回起動時に自動で走るかは未確認。手で `fish_update_completions` を打てば確実) |
| 履歴 | 過去に打ったコマンド全部 | fish の autosuggestion (灰色のゴースト表示、`→` で確定) と fzf.fish の `Ctrl-r` |

Nix 版にはもう 1 つ「パッケージ同梱」(各パッケージが `share/fish/vendor_completions.d/` に置く補完。
herdr / gh / eza など) がありましたが、mise はバイナリを入れるだけで、配布物に補完ファイルが
入っていても fish の探索パスには載せません。mise で入れたツールの補完がどこまで効くかは**未確認**です。
効かないツールがあれば、そのツール自身に補完を吐かせて fish の探索パスに置きます
(例: `gh completion -s fish > ~/.config/fish/completions/gh.fish`。
`~/.config/fish/completions/` はリポジトリ管理外なので、置いたファイルはそのマシン限り)。

確認したいときは実際に候補数を数えられます。

```fish
count (complete -C "git switch --")   # fish 内蔵の git 補完
count (complete -C "herdr ")          # 0 なら herdr の補完は効いていない
```

### alias にも補完が引き継がれる

`vi` (= `nvim`) のような alias も補完が効きます。`home/.config/fish/config.fish` は
fish の `alias` builtin を使っており、生成されるのは単なる別名ではなく
`--wraps` 付きの関数だからです。

```fish
function vi --wraps=nvim --description 'alias vi nvim'
    nvim $argv
end
```

`--wraps=nvim` があるので、`vi <Tab>` は nvim の補完定義をそのまま使います。
abbr の場合はそもそも展開後の実コマンドに対して補完が効くので、この仕組みは要りません。

### 接続直後の 1 枚目のシェルで補完が効かなかった話

**Nix 版の話で、今の構成では起きません。**

Nix 版では「パッケージ同梱」の補完が `~/.nix-profile/share/fish/vendor_completions.d/` にあり、
fish は**起動した時点の** `XDG_DATA_DIRS` から補完の探索パス (`$fish_complete_path`) を組みます。
ログインシェルが fish だと `/etc/profile` → `nix-daemon.sh` を誰も読まないので、
SSH 直後の 1 枚目の fish だけ `XDG_DATA_DIRS` が空のまま起動し、`herdr <Tab>` が
ファイル名補完に落ちていました。`config.fish` で `$fish_complete_path` を後から埋めて対処していました
(詳細は [docs/archive/nix/fish-nix-path.md](../archive/nix/fish-nix-path.md))。

今の構成ではツールを `XDG_DATA_DIRS` 経由で見つけることが無く、PATH も
`conf.d/00-dotfiles.fish` が毎回の起動で組むので、1 枚目と 2 枚目で差が出る理由がありません。

---

## 2. abbreviation を alias より優先する理由

短縮入力には alias ではなく **abbreviation (`abbr`)** を使っています。
abbr はスペースか Enter を打った瞬間に、**コマンドラインの文字列そのものを**
展開します。

```
gst<Space>   →   git status --short --branch
                 ^ この時点で画面上の文字が置き換わる
```

| | abbr | alias |
| --- | --- | --- |
| 画面と履歴に残るもの | 展開後の完全なコマンド | 短縮形のまま |
| 展開後の手直し | できる (オプションを足す・消す) | できない |
| 補完 | 展開後の実コマンドに対して効く | `--wraps` が要る |
| 覚え方 | 打つたびに元のコマンドが目に入る | 元のコマンドを忘れる |
| スクリプト内 | 効かない | 効かない |

履歴に完全なコマンドが残るのが実務上いちばん効きます。半年後に
`Ctrl-r` で履歴を漁ったとき、`gf` ではなく `git fetch --prune` と出るので
何をしたのかが分かります。

一方 `ls` → `eza --icons` のような**常に同じ意味で置き換えたいもの**は
alias のままにしています (毎回 `eza --icons` と展開されても嬉しくないため)。

---

## 3. 定義済み abbreviation 一覧

定義はすべて `home/.config/fish/conf.d/abbr.fish` にあります。
実行時の正確な一覧は `abbr --show` で出ます。

### dotfiles 管理

| 短縮 | 展開 |
| --- | --- |
| `dfi` | `$DOTFILES_DIR/install.sh` |
| `dfc` | `$DOTFILES_DIR/install.sh check` |
| `mu` | `mise upgrade; and $DOTFILES_DIR/install.sh tools` (上げた版へ symlink を張り直すまで) |
| `mo` | `mise outdated` |

`$DOTFILES_DIR` は `./install.sh link` が `~/.config/dotfiles/env` に書き出す
**本体のチェックアウト**のパスです (`install.sh` は worktree からの実行を拒否するので、
worktree を指すことはありません)。展開後も変数のまま残り、実行時に展開されるので、
どのディレクトリからでも打てます。

設定ファイルは symlink なので、**編集しただけなら何も打つ必要はありません**。
`dfi` が要るのは `home/` にファイルを足した / 消したとき (`link`) と、
mise にツールを足したとき (`tools`) です。`dfi` だけだと段階ごとに確認しながら全部を回し、
展開してから `link` や `tools` を書き足せば、その段階だけを確認無しで流せます
(abbr が alias より扱いやすい典型例)。

### git

| 短縮 | 展開 |
| --- | --- |
| `gst` | `git status --short --branch` |
| `gd` / `gds` | `git diff` / `git diff --staged` |
| `gl` | `git log --oneline --graph --decorate --max-count=20` |
| `ga` / `gaa` | `git add` / `git add --all` |
| `gc` / `gca` | `git commit` / `git commit --amend` |
| `gcm` | `git commit -m "…"` (引用符の中にカーソルが入る) |
| `gb` | `git branch` |
| `gsw` / `gswc` | `git switch` / `git switch --create` |
| `gf` | `git fetch --prune` |
| `gp` / `gpl` | `git push` / `git pull` |
| `grb` | `git rebase` |
| `lg` | `lazygit` |

`checkout` ではなく `switch` を既定にしているのは、git 2.23 で
「ブランチを移る」と「ファイルを戻す」に分割された方が曖昧さが無いためです。
hunk 単位の add や rebase の並べ替えのような込み入った操作は `lg` (lazygit) に任せます。

### herdr

| 短縮 | 展開 |
| --- | --- |
| `hd` | `herdr` |
| `hdl` | `herdr session list` |
| `hda` | `herdr session attach` |
| `hdc` | `herdr config check` |

`hdc` は設定を足したあとに不明キーが無いか確かめるためのもので、
[herdr.md](../terminal/herdr.md) でも設定変更のたびに実行するよう書いています。

### 1Password

| 短縮 | 展開 |
| --- | --- |
| `opsi` | `op signin \| source` |
| `opw` | `op whoami` |
| `opr` | `op run --env-file=.env.op --` |

`op signin` は `$SHELL` を見て fish 用の `set` コマンドを吐くので、`eval` ではなく
`source` で読みます。`.env.op` の書式は [1password-direnv.md](../secrets/1password-direnv.md)。

### LaTeX

| 短縮 | 展開 |
| --- | --- |
| `lmk` | `latexmk` |
| `lmkc` | `latexmk -c` (中間ファイルだけ消す) |

`~/.latexmkrc` で platex ルートを既定にしているので、`-pdfdvi` のような
オプションは付けていません ([latexmk.md](../cli/latexmk.md))。

---

## 4. abbr ではなく関数にしているもの

abbr は「打った文字列を別の文字列に置き換える」だけなので、**引数を受けて分岐する**
ものや **カレントディレクトリを変える**ものは書けません。そこは関数にして
`home/.config/fish/functions/<name>.fish` に置きます。fish の autoload に乗るため
**シェル起動時のコストはゼロ**です (`config.fish` に直書きした場合と違い、
呼ばれるまで読まれません)。

| コマンド | できること | 定義場所 |
| --- | --- | --- |
| `dev [query]` | ghq 配下 (clone も worktree も) を fzf で選んで `cd`。herdr の中ならワークスペース名も追従する | `home/.config/fish/functions/dev.fish` |
| `ghq-path [query]` | 同じ一覧からパスだけを返す (`dev` の下請け。`ls (ghq-path)` のようにも使える) | `home/.config/fish/functions/ghq-path.fish` |
| `gwq cd` / `gwq add` | **カレントリポジトリの** worktree 間を移動 / 作成して移動 | `./install.sh post` が生成する `~/.local/share/dotfiles/gwq.fish` |

`dev` と `gwq cd` は守備範囲が違います。**リポジトリをまたぐなら `dev`、
同じリポジトリの worktree 間なら `gwq cd`** です。

`gwq` の 2 つは自前の関数ではなく、gwq が `gwq completion fish` で吐く
**シェル統合スクリプト**です。`cd.launch_shell = false`
(`home/.config/gwq/config.toml`) を設定したときだけ出力され、
これが無いと `gwq cd` は「新しいシェルを起こしてその中で移動する」ため、
worktree を渡り歩くたびにシェルが積み上がります。
生成と読み込みの仕組みは
[git-worktree.md 7-3 章](../git/git-worktree.md#7-3-移動を作る--シェル統合と-dev)。

> `dev` / `ghq-path` は fish 専用です。abbr と同じく、対話 bash は fish に
> `exec` するので実害はありません ([6 章](#6-注意点))。

---

## 5. 追加・変更のしかた

**abbr は `home/.config/fish/conf.d/abbr.fish` の、そのツールの節に足します。**
Nix 版ではツールごとのモジュールに散らしていましたが、今は 1 ファイルにまとめ、
`# ─── git ───` のような見出しで区切っています。ツールを外すときはその節ごと消します。

```fish
abbr -a foo 'some --long --command'
```

### カーソル位置を指定する

```fish
# 展開後、% があった位置にカーソルが来る
abbr -a gcm --set-cursor 'git commit -m "%"'
```

### 特定コマンドの後ろでだけ展開する

fish 4.6 以降はコマンド限定 abbr が使えます。グローバルな名前空間を
汚さずに済むので、2 文字の短い綴りを使いたいときに向いています (未確認: この書式で試していない)。

```fish
# `git st` のときだけ展開される。単体の `st` は展開されない
abbr -a st --command git status
```

### 反映

`abbr.fish` は symlink なので、**保存した時点でリポジトリと同じ内容**です。
新しく開いた fish から効きます。今のシェルにすぐ効かせるなら:

```fish
source ~/.config/fish/conf.d/abbr.fish
```

関数のように `home/.config/fish/` に**ファイルを新しく足した**ときだけ、
`./install.sh link` (または `dfi`) で symlink を張ってください。

---

## 6. 注意点

- **fish 専用**。bash では abbr は効きません。bash は対話なら fish に
  `exec` する構成 (`home/.config/dotfiles/bashrc`) なので実害はほぼありませんが、
  非対話の bash に落ちる経路では使えません。
- **シェルスクリプトでは効かない**。abbr も alias も対話シェルの機能です。
  スクリプトには展開後の完全なコマンドを書いてください。
- **展開されるのはコマンドの先頭語だけ**。`position` の既定が `"command"`
  なので、`echo gd` の `gd` のように引数位置に来たものは展開されません。
- **既存コマンドと綴りが衝突しないか確認する**。abbr はコマンド先頭で
  展開されるので、同名の実コマンドがあると意図せず置き換わります。
  追加前に `command -v <綴り>` で確認してください
  (現在の定義は、Nix 版の環境で衝突が無いことを確認済み。mise で入れた環境では未確認)。
