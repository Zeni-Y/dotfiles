# Neovim + LazyVim — 使い方とライフサイクル

エディタは Neovim に [LazyVim](https://www.lazyvim.org/) を載せた構成です。
**Neovim 本体と外部コマンドだけを mise / L0 で入れ、エディタ設定とプラグインは
`~/.config/nvim` (リポジトリ管理外) に置く**、という分担になっています
(唯一の例外は [`lua/plugins/` に dotfiles が配るファイル](#dotfiles-が配る-luaplugins-のファイル))。

> 記載しているキーマップは、このリポジトリで実際に入っている LazyVim
> (`install_version: 8`, picker/explorer が **snacks** な世代) のものです。
> 現物は `<leader>sk` (Keymaps ピッカー) か `:map` で確認できます。

---

## 目次

1. [責務の分担](#1-責務の分担)
2. [ライフサイクル](#2-ライフサイクル)
3. [ファイルとディレクトリの役割](#3-ファイルとディレクトリの役割)
4. [基本操作](#4-基本操作)
5. [設定を変える](#5-設定を変える)
6. [LSP・フォーマッタ・リンタ](#6-lspフォーマッタリンタ)
7. [更新・ロールバック・作り直し](#7-更新ロールバック作り直し)
8. [ハマりどころ](#8-ハマりどころ)

---

## 1. 責務の分担

| 層 | 管理者 | 実体 |
| --- | --- | --- |
| Neovim 本体 / node / tree-sitter | mise (`home/.config/mise/config.toml`) | `~/.local/share/mise/installs/` (`~/.local/bin/nvim` の symlink から呼ぶ) |
| LazyVim が要求する外部コマンドのうち ripgrep / fd / lazygit | mise (同上) | 同上 |
| 同じく git / gcc / make / curl / unzip | L0 (`packages/apt.txt`) | `/usr/bin` |
| `EDITOR` / `VISUAL` | `home/.config/fish/conf.d/00-dotfiles.fish` / `home/.config/dotfiles/bashrc` | 環境変数 |
| `vi`・`vim` エイリアス | `home/.config/fish/config.fish` / `home/.config/dotfiles/bashrc` | シェル alias |
| **エディタ設定 (options / keymaps / plugins)** | **ユーザ (リポジトリ管理外)** | `~/.config/nvim/` |
| うち「マシン間で揃えたい」プラグイン spec | dotfiles (`home/.config/nvim/lua/plugins/`) | `~/.config/nvim/lua/plugins/<name>.lua` (symlink) |
| **プラグイン本体** | **lazy.nvim** | `~/.local/share/nvim/lazy/` |
| **LSP サーバ・フォーマッタ** | **mason.nvim** | `~/.local/share/nvim/mason/` |

`~/.config/nvim` を丸ごとリポジトリに入れて symlink することは**あえてしていません**。

- 中身は LazyVim starter を初期値にして手元で育てるもので、starter 側の構成
  (`init.lua` / `lua/config/*.lua` / `example.lua`) をこのリポジトリで抱え込みたくない
- `lazy-lock.json` / `lazyvim.json` は **Neovim 自身が書き込むファイル**で、
  リポジトリに入れると `:Lazy update` のたびにマシンごとの差分が出る

Nix 版では `programs.neovim` (Home Manager のモジュール) を避ける理由として
「生成した `init.lua` が読み取り専用の Nix store に置かれ、`lazy-lock.json` も書けない」が
ありましたが、今は symlink 先が書き込めるリポジトリなので、残っている理由は上の 2 つです。

`install.sh` は `home/` のファイルを**ファイル単位で**張るので、`home/.config/nvim/` に
置いたファイルだけが symlink になり、starter が置くファイルとは同じディレクトリで共存します。

つまり **`./install.sh` を流し直してもエディタの設定は変わりません** (starter を置くのは初回だけ)。
これは意図的なトレードオフです (プラグイン更新のたびにリポジトリに差分を出さない /
マシン間の再現性は `~/.config/nvim` を自分で git 管理して担保する)。

---

## 2. ライフサイクル

```
1. ./install.sh (link → … → post)
     ├─ link: ~/.config/nvim/lua/plugins/snacks-explorer.lua だけを先に symlink
     └─ post: ~/.config/nvim/init.lua が「無いときだけ」LazyVim starter を clone して中身をコピー
          │    (.git は削除。以降は完全に自分の設定として扱える)
          └─ init.lua が既にあれば一切触らない  ← 2 回目以降の install.sh は no-op

2. 初回 nvim 起動
     ├─ init.lua → lua/config/lazy.lua が lazy.nvim を bootstrap
     │    (~/.local/share/nvim/lazy/lazy.nvim に clone)
     ├─ LazyVim 本体 + 既定プラグインを取得してインストール
     └─ 取得したリビジョンを ~/.config/nvim/lazy-lock.json に固定

3. 日常
     ├─ :Lazy            プラグインの状態確認・インストール・削除
     ├─ :Lazy update     更新して lazy-lock.json を書き換え
     ├─ :LazyExtras      言語サポート等の Extra を有効化 (lazyvim.json に記録)
     ├─ :Mason           LSP / フォーマッタのインストール
     └─ :checkhealth     外部コマンドや設定の不足チェック

4. 壊れた・作り直したい
     └─ rm -rf ~/.config/nvim ~/.local/share/nvim ~/.local/state/nvim ~/.cache/nvim
        ./install.sh link post   → symlink を張り直し、starter を取り直して 2. からやり直し
```

「ディレクトリの有無」ではなく `init.lua` の有無で判断しているのは、`link` が
`lua/plugins/` の 1 ファイルを先に置くので、`~/.config/nvim` 自体は初回から存在するためです。

clone に失敗したとき (ネットワークが無い環境など) は
`LazyVim starter の取得に失敗した (ネットワーク?)。後で ./install.sh post` と警告を出して
残りの手順は続行します。後から `./install.sh post` を流し直せば取り直します。

---

## 3. ファイルとディレクトリの役割

| パス | 誰が書く | 中身 |
| --- | --- | --- |
| `~/.config/nvim/init.lua` | starter (以後ユーザ) | `lua/config/lazy.lua` を読むだけ |
| `~/.config/nvim/lua/config/options.lua` | ユーザ | `vim.opt.*` (LazyVim 既定の上書き) |
| `~/.config/nvim/lua/config/keymaps.lua` | ユーザ | 追加・上書きするキーマップ |
| `~/.config/nvim/lua/config/autocmds.lua` | ユーザ | autocmd |
| `~/.config/nvim/lua/config/lazy.lua` | starter | lazy.nvim の bootstrap と LazyVim の読み込み |
| `~/.config/nvim/lua/plugins/*.lua` | ユーザ | プラグインの追加・上書き (ファイル名は自由) |
| `~/.config/nvim/lua/plugins/snacks-explorer.lua` | **dotfiles** | 下記「dotfiles が配る…」参照。リポジトリの `home/.config/nvim/lua/plugins/snacks-explorer.lua` への symlink |
| `~/.config/nvim/lazy-lock.json` | lazy.nvim | プラグインの固定リビジョン (**git 管理推奨**) |
| `~/.config/nvim/lazyvim.json` | LazyVim | 有効化した Extra の一覧 |
| `~/.local/share/nvim/lazy/` | lazy.nvim | プラグインの実体 |
| `~/.local/share/nvim/mason/` | mason.nvim | LSP / フォーマッタのバイナリ |
| `~/.local/state/nvim/` | Neovim | undo 履歴・shada・セッション・ログ |

`~/.config/nvim` ごと別リポジトリで管理したい場合は、そこで `git init` して push すれば
よいだけです。この dotfiles 側は「無ければ starter を置く」と `lua/plugins/` の 1 ファイルを
張る以上のことをしません。

---

## 4. 基本操作

`<leader>` は **Space**。`<leader>` を押して少し待つと **which-key** が
候補一覧を出すので、キーを覚えていなくても辿れます。
`<leader>sk` で全キーマップをあいまい検索できます。

### VS Code との対応

| VS Code | LazyVim | キー |
| --- | --- | --- |
| エクスプローラー | snacks.explorer | `<leader>e` (root) / `<leader>E` (cwd) |
| Ctrl+P (ファイル検索) | snacks.picker | `<leader><space>` または `<leader>ff` |
| Ctrl+Shift+F (全文検索) | snacks.picker | `<leader>/` または `<leader>sg` |
| 開いているファイルのタブ | bufferline | `<S-h>` / `<S-l>` |
| エディタ分割 | ウィンドウ | `<leader>\|` (右) / `<leader>-` (下) |
| ソース管理パネル | lazygit | `<leader>gg` |
| 差分表示 (行の gutter) | gitsigns | `]h` / `[h` で hunk 移動 |
| IntelliSense | nvim-lspconfig + blink.cmp + mason | `gd` / `K` / `<leader>ca` |
| 問題パネル | trouble | `<leader>xx` |
| 統合ターミナル | snacks.terminal | `<C-/>` |
| Ctrl+Shift+H (置換) | grug-far | `<leader>sr` |

### 「新しいタブを開く」— バッファ / ウィンドウ / タブページ

Neovim の「タブ」は VS Code のタブとは意味が違います。ここを混同しやすいので整理します。

| 概念 | 実体 | 主な操作 |
| --- | --- | --- |
| **バッファ** | 開いているファイル 1 つ。VS Code の「タブ」に相当し、bufferline に並ぶ | 次/前: `<S-l>` / `<S-h>`、閉じる: `<leader>bd`、一覧: `<leader>,` |
| **ウィンドウ** | 画面の分割領域。VS Code の「エディタグループ」 | 分割: `<leader>\|` / `<leader>-`、移動: `<C-h/j/k/l>`、閉じる: `<leader>wd`、最大化: `<leader>wm` |
| **タブページ** | ウィンドウ配置一式のセット。VS Code に相当物なし (近いのはウィンドウ) | 新規: `<leader><tab><tab>`、次/前: `<leader><tab>]` / `<leader><tab>[`、閉じる: `<leader><tab>d`、他を閉じる: `<leader><tab>o` |

日常的に使うのはバッファとウィンドウで、タブページはあまり使いません。
「作業一式を切り替えたい」なら、Neovim のタブページより
**herdr app のタブ / ワークスペース** ([docs/terminal/herdr.md](../terminal/herdr.md)) を使うほうが素直です。

### よく使うキー

| 操作 | キー |
| --- | --- |
| ファイル検索 (プロジェクトルート) | `<leader><space>` / `<leader>ff` |
| 最近開いたファイル | `<leader>fr` |
| 全文検索 (grep) | `<leader>/` / `<leader>sg` |
| カーソル下の語を検索 | `<leader>sw` |
| バッファ一覧 | `<leader>,` |
| ファイルツリー | `<leader>e` |
| 定義へジャンプ / 参照一覧 | `gd` / `gr` |
| ホバードキュメント | `K` |
| コードアクション / リネーム | `<leader>ca` / `<leader>cr` |
| 診断一覧 (trouble) | `<leader>xx` |
| フォーマット | `<leader>cf` |
| lazygit | `<leader>gg` |
| git status / diff ピッカー | `<leader>gs` / `<leader>gd` |
| ターミナル (トグル) | `<C-/>` |
| 保存 | `<C-s>` |
| プラグイン管理画面 | `<leader>l` |
| Extra の有効化 | `:LazyExtras` |
| 全部終了 | `<leader>qq` |
| セッション復元 (persistence) | `<leader>qs` |
| ジャンプ (flash) | `s` |
| キーマップ検索 | `<leader>sk` |

---

## 5. 設定を変える

| やりたいこと | 触る場所 |
| --- | --- |
| オプション (行番号・インデント・折返しなど) | `~/.config/nvim/lua/config/options.lua` |
| キーマップの追加・上書き | `~/.config/nvim/lua/config/keymaps.lua` |
| autocmd | `~/.config/nvim/lua/config/autocmds.lua` |
| プラグイン追加 / 既定プラグインの上書き・無効化 | `~/.config/nvim/lua/plugins/*.lua` |
| 言語サポートなどの一括有効化 | `:LazyExtras` |
| カラースキーム | `lua/plugins/*.lua` で `LazyVim` の `opts.colorscheme` |

`~/.config/nvim/lua/plugins/` に置いた `.lua` は **lazy.nvim の spec を返すだけ**です。
starter の `lua/plugins/example.lua` に典型例が全部入っているので、まずそれを読むのが早いです。

```lua
-- ~/.config/nvim/lua/plugins/my.lua
return {
  -- プラグインを足す
  { "folke/todo-comments.nvim", opts = {} },

  -- LazyVim の既定設定を上書きする (同じ名前で opts を書くとマージされる)
  {
    "nvim-lualine/lualine.nvim",
    opts = { options = { globalstatus = false } },
  },

  -- 既定プラグインを無効化する
  { "folke/flash.nvim", enabled = false },

  -- LazyVim 本体のオプション (カラースキームなど)
  { "LazyVim/LazyVim", opts = { colorscheme = "catppuccin" } },
}
```

なお LazyVim 既定の options (`number` / `relativenumber` / `expandtab` /
`tabstop=2` / `shiftwidth=2` / `ignorecase` / `smartcase` / `termguicolors` 等) は
このリポジトリがさらに以前 Nix 側の `extraConfig` で持っていた値と同じなので、
移植は不要でした。変えたくなったら `options.lua` に書きます。

### dotfiles が配る `lua/plugins/` のファイル

「どのマシンでも同じにしたい」プラグイン spec に限り、この dotfiles 側の
`home/.config/nvim/lua/plugins/` に置き、`./install.sh link` が
`~/.config/nvim/lua/plugins/` に **ファイル単位で** symlink します。

| dotfiles 側 | 配布先 | 中身 |
| --- | --- | --- |
| `home/.config/nvim/lua/plugins/snacks-explorer.lua` | `~/.config/nvim/lua/plugins/snacks-explorer.lua` | ファイルツリーで隠しファイルと gitignore 済みを常時表示 (`.git` は除外) |

`lua/plugins/*.lua` は lazy.nvim が**読むだけ**で書き戻さないため、リポジトリに置いても
マシンごとの差分が出ません (`lazy-lock.json` とはここが違う)。
ディレクトリごと張らずファイル単位にしているのは、starter の `example.lua` と同居させるのと、
手元で 1 ファイル試しに足せるようにするためです。

- **編集はどちらのパスからでもよい**。配布先は書き込めるリポジトリのファイルへの symlink なので、
  nvim で `~/.config/nvim/lua/plugins/snacks-explorer.lua` を開いて保存すれば
  リポジトリの `home/` 側が変わります (git に差分が出る)。反映は `:Lazy reload` か nvim 再起動。
- **新しいファイルを足したら `./install.sh link`** (または `dfi`) で symlink を張ります。
- 既に同名の実ファイルが `~/.config/nvim/lua/plugins/` にあると、`link` は
  `~/.local/share/dotfiles/backup/<日時>/` に退避してから張ります。中身を見て、要らなければ消します。

---

## 6. LSP・フォーマッタ・リンタ

入り口は 2 つあります。

1. **`:LazyExtras`** — 言語ごとの束 (LSP + treesitter パーサ + フォーマッタ設定) を
   まとめて有効化する。`lang.nix`, `lang.python`, `lang.typescript` など。
   選んだ内容は `~/.config/nvim/lazyvim.json` に記録され、再起動後に反映されます。
2. **`:Mason`** — 個別の LSP サーバ / フォーマッタをインストールする。
   実体は `~/.local/share/nvim/mason/` に落ちます。

不足している外部コマンドは `:checkhealth lazyvim` (と `:LazyHealth`) が教えてくれます。
`node` は mason 経由で入る多くのサーバが要求するため mise で入れてあります (`node = "lts"`)。
bash-language-server と pyright は mise の `npm:` バックエンドでも入れています
(`home/.config/mise/config.toml`)。

フォーマットは **conform.nvim** (`<leader>cf`、保存時自動フォーマットは
`<leader>uf` でトグル)、リントは **nvim-lint** が担当します。

---

## 7. 更新・ロールバック・作り直し

```vim
:Lazy update     " プラグインを更新し lazy-lock.json を書き換える
:Lazy restore    " lazy-lock.json のリビジョンに戻す (更新の切り戻し)
:Lazy clean      " spec から消えたプラグインを削除
:Lazy profile    " 起動時間のプロファイル
```

- **`lazy-lock.json` がプラグインの lock ファイル**です。これを git 管理していれば
  「同じプラグイン構成」を別マシンで再現できます。
- **このリポジトリの履歴とは無関係**です。dotfiles を `git` で巻き戻しても
  プラグインは戻りません。戻したいときは `:Lazy restore`。
- Neovim 本体の更新は `mise upgrade neovim` → `./install.sh tools` (abbr の `mu` は全ツールで両方やる)。
- 完全に作り直すとき (リポジトリのルートで):
  ```bash
  rm -rf ~/.config/nvim ~/.local/share/nvim ~/.local/state/nvim ~/.cache/nvim
  ./install.sh link post   # symlink を張り直し、starter を取り直す
  ```
  設定を残したい場合は `~/.config/nvim` を消す前に別リポジトリへ push しておくこと。

---

## 8. ハマりどころ

- **`~/.config/nvim` はリポジトリの管理下に無い** (`lua/plugins/` の symlink を除く)。
  `./install.sh` をやり直しても、dotfiles を巻き戻しても、エディタの設定とプラグインは元に戻りません (意図的)。
  再現性が欲しければ `~/.config/nvim` 自体を git 管理してください。
- **`install.sh post` は「無いときだけ」clone する**。既に `~/.config/nvim/init.lua` があれば
  starter で上書きされることはありません (逆に言うと、starter が更新されても
  追従しません。追従したいときは
  <https://github.com/LazyVim/starter> の差分を自分で取り込みます)。
- **この構成に telescope も neo-tree も入っていない**。LazyVim
  `install_version: 8` 以降の既定は **snacks.picker / snacks.explorer** です。
  ネット上の記事が `<leader>ff` を telescope 前提で説明していても、キーは同じで
  実装だけが違う、と読み替えてください。telescope や neo-tree に戻したいなら
  `:LazyExtras` で `editor.telescope` / `editor.neo-tree` を有効化します。
- **`vim` はエイリアスなのでスクリプトからは効かない**。`vi` / `vim` は fish/bash の
  alias として定義しているだけなので、シェルスクリプト中の `vim ...` は
  システムの vim (あれば) に落ちます。確実に nvim を使いたい箇所では `nvim` と書きます。
- **mason が落としてくるバイナリは配布元のビルド済みバイナリ**です。
  普通の Ubuntu では問題ありませんが、glibc の古い共有サーバでは
  起動できないものがあるかもしれません (未確認)。nvim 本体は古い glibc (2.17) 向けのビルドを、
  tree-sitter は 2.39 以上を要求するものを入れています (→ [README.md の「7. よくあるトラブルと対処法」](../../README.md#7-よくあるトラブルと対処法))。その場合は mason を使わず、必要な LSP を
  `home/.config/mise/config.toml` に足して (`npm:` バックエンドなど) `lspconfig` から使うのが確実です。
- **`:checkhealth` の警告をまず読む**。外部コマンド不足は、fd / ripgrep / lazygit なら
  mise (`home/.config/mise/config.toml`)、gcc / make / unzip なら L0 (`packages/apt.txt`) の問題です。
  `./install.sh check` (abbr `dfc`) でまとめて確かめられます。
