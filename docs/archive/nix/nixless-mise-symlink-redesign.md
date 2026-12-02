# Nix をやめて「root 層 / ユーザー層 / 設定の symlink」に作り直す

## Context

dotfiles-nix は Nix Flakes + Home Manager で `~/` を宣言的に管理してきたが、運用してみて次が重くなった。

- **root の無い共有サーバーで使えない。** multi-user Nix は `/nix` の作成と daemon に root が要る。
  nix-portable は設計から外している (遅い・壊れやすい)。結果、一番 dotfiles が欲しい場所で使えない。
- **Docker の中で手間が多い。** systemd が無いので nix-daemon をビルド時と起動時に自前で上げ下げし、
  焼き込まれたソケットの残骸で `Connection refused` になる、といった Nix 固有の問題に時間を使っている
  (docker/working/bake-dotfiles.sh・entrypoint.sh の大半がそれ)。
- **設定 1 行の変更にも評価 → ビルド → switch が要る。** 生成物は読み取り専用の store への symlink なので、
  ツール自身が書くファイル (gwq の config、Claude の settings.json、nvim の lazy-lock.json) と毎回衝突し、
  `force = true` や「管理外にする」例外を積み上げてきた。

一方で Nix で得ていたもののうち、実際に効いていたのは

1. 必要な CLI をまとめて入れられる (root 不要で、Linux / macOS 共通の一覧)
2. 設定ファイルを 1 か所 (このリポジトリ) から配れる
3. バージョンを固定できる

で、(3) の厳密さ (ビット単位の再現性) は個人の開発環境では必須ではなかった。
(1) と (2) は Nix 無しでも、もっと単純な仕組みで満たせる。

## 方針

**「root が要るもの」と「要らないもの」を分け、その環境で入るものだけ入れる。**
root の無い共有サーバーでも、ユーザー層だけで普段の環境の大半が再現できる状態を目標にする。

| 層 | 中身 | root | 仕組み |
| --- | --- | --- | --- |
| L0 システム | コンパイラ・ロケール・socat・LibreOffice・日本語フォント・sshd | 要る | `packages/apt.txt` などの一覧 + `scripts/system.sh` (**人間が sudo で実行**) |
| L1 ツール | fish / neovim / rg / fzf / herdr / claude / codex など CLI 全般 | 要らない | **mise** が GitHub Releases などのビルド済みバイナリを `~/.local/share/mise` に入れる |
| L2 設定 | fish / git / herdr / wezterm / Claude の指示ファイルなど | 要らない | `home/` 以下を `~/` の同じ相対パスへ **ファイル単位で symlink** |
| L3 生成物 | git の個人情報・Codex の AGENTS.md・fish プラグイン・gwq の fish 統合 | 要らない | `install.sh` が生成する (リポジトリには置かない) |

L0 が入らない環境 (共有サーバー) では L1〜L3 だけを適用し、欠けているものは
`./install.sh check` が一覧で教える。L0 に依存する機能 (LibreOffice での pptx 確認、WSL の agent 中継) は
「その環境では使えない」で済ませ、無理に代替しない。例外は TeX Live で、公式の `install-tl` が
root 無しでホーム配下に入れられるので、L0 (apt) と L1 相当 (`scripts/texlive.sh`) の両方を用意する。

### なぜ mise か

| 候補 | root | 採らなかった理由 / 採った理由 |
| --- | --- | --- |
| Nix (現状) | 要る (`/nix`) | 共有サーバーで使えない。上の Context |
| Homebrew (Linuxbrew) | 実質要る | `/home/linuxbrew` 以外の prefix はボトルが使えずソースビルドになる |
| conda / pixi | 不要 | CLI ツールの品揃えが薄い (herdr・gwq・claude が無い) |
| ディストリのパッケージ | 要る | 共有サーバーで使えないうえ Ubuntu / macOS で一覧が分かれる |
| **mise** | **不要** | 単一の静的バイナリ。aqua / GitHub Releases のビルド済みバイナリを入れるので、静的リンクのものなら古い glibc の共有サーバーでも動く。1 つの TOML で Linux / macOS 共通。`os = [...]` で OS ごとの出し分けもできる |

chezmoi は以前に設計から外した (テンプレートと独自の状態ファイルが重い)。L2 は
「`home/` のファイルを `~/` に symlink するだけ」の 50 行程度のシェルで足りるので、専用ツールは入れない。
symlink なので、リポジトリを編集すると **switch 無しで即座に反映される**。

### バージョン固定をどこまでやるか

Nix の flake.lock ほどの固定はしない。mise の設定は基本 `latest` にし、更新は `mise upgrade`。
マシン間でバージョンがずれることは許容する (個人の開発環境で、ずれて困った実例が無いため)。
困るツールが出たら、そのツールだけ `config.toml` にバージョンを書く。
mise 本体だけは `install.sh` にバージョンと sha256 の確認を書き、`curl | sh` はしない。

## 構成

```
install.sh                 入口。root 不要。何度実行してもよい
user.env                   個人情報 (旧 flake.nix の userInfo)
home/                      ~/ にそのまま symlink する設定 (.config/ .claude/ .local/ .latexmkrc)
packages/                  root が要るもの (apt.txt / apt-office.txt / apt-tex.txt / Brewfile)
scripts/                   lib.sh / system.sh / texlive.sh / codex-agents.sh
docker/working/            apt (L0) + install.sh (L1〜L3) を焼き込むだけの Dockerfile
docker/debug/              sudo の無いユーザーで install.sh を試す箱 (共有サーバーの再現)
```

`install.sh` の手順:

1. `link`    — `home/` 以下を `~/` へ symlink。既存の実ファイルは退避してから張る (2026-12 以降は `~/.local/share/dotfiles/backup/<日時>/`)
2. `rc`      — `~/.bashrc` (macOS は `~/.zshrc`) に 1 行だけ `source` を足す。シェルの rc 全体は奪わない
   (共有サーバーでは管理者が配った `.bashrc` に `module load` などが書かれていることがあるため)
3. `env`     — `user.env` から `~/.config/git/local` (user.name など) と `~/.config/dotfiles/env` を生成
4. `tools`   — mise 本体を `~/.local/bin` に入れ、`mise install`
5. `post`    — fisher で fish プラグイン、gwq の fish 統合、LazyVim starter、Codex の AGENTS.md
6. `check`   — L0 で欠けているもの、張られていない symlink を一覧表示 (何も変更しない)

worktree から実行すると symlink の先が worktree になり、worktree を消した瞬間に全部切れる。
`install.sh` は worktree からの実行を拒否する (`--force` で上書き)。

## 旧モジュールの行き先

| 旧 | 新 |
| --- | --- |
| `home/packages.nix` ほか `home.packages` | `home/.config/mise/config.toml` (L1) / `packages/apt.txt` (gcc・make など L0) |
| `home/shell/fish.nix` + 各モジュールの `programs.fish.*` | `home/.config/fish/` (conf.d / functions / config.fish / fish_plugins) |
| `home/shell/bash.nix` / `home/darwin.nix` の zsh | `home/.config/dotfiles/bashrc` / `zshrc` + rc への 1 行 |
| `home/git.nix` | `home/.config/git/config` + `ignore`。個人情報は `user.env` → `~/.config/git/local` |
| `home/cli/{bat,gh,gwq,direnv}.nix` | それぞれの設定ファイルを `home/.config/<tool>/` に |
| `home/cli/{fzf,zoxide,eza}.nix` | `config.fish` で `fzf --fish \| source` など、各ツール公式の統合 |
| `home/cli/onepassword.nix` | op は mise。Windows 版 op.exe への中継 (既定で無効だった) は移植しない |
| `home/cli/hiraku.nix` | `home/.local/bin/hiraku` + `home/.local/share/hiraku/` |
| `home/cli/office.nix` | `packages/apt-office.txt` (L0)。fontconfig の置換設定は `home/.config/fontconfig/` |
| `home/cli/texlive.nix` | `packages/apt-tex.txt` (L0) か `scripts/texlive.sh` (root 無し)。`.latexmkrc` は `home/` |
| `home/herdr.nix` / `home/wezterm.nix` | `home/.config/herdr/config.toml` / `home/.config/wezterm/wezterm.lua` |
| `home/wsl-ssh-agent.nix` | `home/.config/systemd/user/wsl-ssh-agent-relay.service` + `home/.local/bin/wsl-ssh-agent-relay`。socat は L0 |
| `home/editors/neovim.nix` | neovim / node / tree-sitter は mise。starter の取得は `install.sh post` |
| `home/claude-code/` | `home/.claude/` (CLAUDE.md と rules/ をファイル単位で symlink) |
| `home/codex.nix` | `scripts/codex-agents.sh` が `~/.codex/AGENTS.md` を生成 |
| `scripts/setup.sh` (Nix の導入) | 不要。`scripts/system.sh` は L0 のパッケージを入れるだけ |
| `scripts/configure-user.sh` | `user.env` を直接編集する |
| `docker/working_nixos/` | 廃止 (Nix 前提の箱なので) |
| `docs/nix/` / `docs/shell/fish-nix-path.md` | `docs/archive/nix/` へ退避 |

## 失うもの (受け入れる)

- **ビット単位の再現性と世代のロールバック。** 代わりに設定は git の履歴で戻す。ツールは `mise use <tool>@<ver>` で戻す。
- **nix-direnv (`use flake`)。** プロジェクトの開発環境は mise の `mise.toml` (プロジェクトごと) に寄せる。
- **Linux で WezTerm 本体を入れること。** リモートのサーバーでは使っていない。設定ファイルだけ配る。

## 移行手順 (人間が各マシンで 1 回)

1. 本体のチェックアウトをこのブランチのマージ後に更新する
2. `home-manager uninstall` で Home Manager の symlink と世代を外す
   (外さないと `~/.config/fish/` などが store への symlink のまま残り、`install.sh link` が退避して張り直すことになる)
3. `./scripts/system.sh` で L0 の不足を確認し、必要なら `sudo` で入れる
4. `./install.sh`
5. 動作を確認したら Nix 本体の削除は任意 (`/nix/nix-installer uninstall`)

## 検証

- `bash -n` / `shellcheck` を全スクリプトに掛ける
- `HOME` を一時ディレクトリにして `./install.sh link env check` を実行し、張られる symlink を確認する
- 2026-12-01: 作業用コンテナ (Ubuntu 24.04、x86_64) で、空の仮 HOME に対して `./install.sh` を通しで実行した。
  - 初回は 23 秒で終わった。31 ツールのうち node だけが `libatomic.so.1` が無くて失敗し、node に依存する
    npm のツール 2 つも入らなかった。`libatomic1` を `packages/apt.txt` に足し、
    `check` に node の行を加えた。libatomic を見える状態にして再実行すると、31 ツールすべてが入った。
  - `~/.local/bin` に張った全ツールで `--version` が通った。fish の対話起動は 51ms で、`fish -c exit` は 23ms。
  - LazyVim は `Lazy! sync` でプラグイン 32 個が入り、treesitter のハイライトも効いた。
    ただし、ssh 鍵の無い HOME では git の `insteadOf` (https → ssh) によってプラグインの clone が失敗した。
    これを受けて ssh への書き換えをやめた (下の追記)。
  - 2 回目の実行は 1 秒で、symlink も退避ファイルも rc も増えなかった。
- 未確認: `docker/debug` (sudo の無いユーザー)、macOS、zsh 経由の起動

## 追記 (2026-12-01): mise は「入れるときだけ」にする

当初は mise の shims (`~/.local/share/mise/shims`) を PATH に置く案だったが、実行のたびに mise 本体を挟むので、
`install.sh tools` が `mise install` の後で各ツールの実体を `~/.local/bin` に symlink する方式に変えた。
shims も `mise activate` も使わない。PATH に足すのは `~/.local/bin` だけになる。

作業環境 (Docker コンテナ、Xeon Gold 5217、カーネル 4.18) での実測。値は 20〜50 回の平均:

| 対象 | 1 回あたり |
| --- | --- |
| `rg --version` を直接実行 | 0.9〜1.0ms |
| 同じものを shims 経由で実行 | 12〜19ms |
| `mise hook-env` (`mise activate` がプロンプトごとに実行) | 10〜16ms |
| `fish -c exit` に `mise activate fish \| source` を足したときの増分 | +28ms |
| `mise --version` (musl 版 / glibc 版) | 9.2ms / 3.9ms |

mise 内部の処理は `MISE_TIMINGS` で見ると約 1.6ms で、残りは 180〜200MB あるバイナリの起動そのもの
(大半がカーネル時間で、再配置によるページフォールト。musl 版は 1 回の起動で約 2,000 回、glibc 版は約 500 回)。
バイナリを tmpfs (`/dev/shm`) に置いても変わらなかったので、overlayfs は原因ではない。

`mise activate` は PATH にツールごとのディレクトリを足すので、ツールが 30 個なら 30 か所強増える。

※ この追記の前に会話で「shims 経由 170ms」と伝えたのは、計測スクリプトの単位換算の誤りで 10 倍に膨らんでいた。上の表が正しい値。

## 追記 (2026-12-01): GitHub との通信を https + gh にする

`url."git@github.com:".insteadOf` による ssh への一本化をやめた。GitHub とは https で通信し、
認証は `gh auth git-credential` (credential helper) に任せる。コミットへの署名もしない。
agent の無い文脈 (nvim の初回のプラグイン取得・`docker exec`・cron) で公開リポジトリの clone まで止まり、
1Password の確認待ちも挟まって、処理があちこちで中断されていたため。
`install.sh` の `GIT_CONFIG_GLOBAL=/dev/null` のような回避策も要らなくなった。
ssh 鍵はサーバーへのログイン用にだけ残す。詳細は `docs/git/github-auth.md`。

## 追記 (2026-12-01): 古い glibc への対応と agy

全ツールの glibc 要求を `readelf` で調べたところ、レジストリの既定で入る bat / yazi / tree-sitter が glibc 2.39、
nvim が 2.34 を要求し、RHEL 8 (2.28) や Ubuntu 22.04 (2.35) の共有サーバーで動かないことが分かった。

- bat / fd / ripgrep / eza / yazi は `github:` バックエンドにし、`platforms.linux-x64.asset_pattern` で musl 版を選ぶ。
  mise に「musl を優先する」全体設定は無く、`matching` は `platforms` の中では使えない (いずれも実測)。
- nvim は Linux だけ `github:neovim/neovim-releases` (glibc 2.17 向けのビルド) にし、macOS はレジストリの `neovim`。
- tree-sitter には古い glibc 向けのビルドが無いので、そのまま (README に制約として記載)。

これで glibc に動的リンクしているものは tree-sitter (2.39)・node (2.28)・claude (2.26)・nvim / uv (2.17) だけになった。

Antigravity CLI (`agy`) は Google の配布サーバーにあり、公式の導入は `curl ... | bash`。`install.sh tools` は
同じマニフェスト (版・URL・sha512) を読んで musl 版を `~/.local/bin/agy` に置くところまでを自前で行い、
シェルの rc を書き換える `agy install` は走らせない。更新は agy 自身に任せる。
