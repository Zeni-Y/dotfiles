# ─────────────────────────────────────────────────────────────
# 対話 fish の設定
#
# PATH と環境変数は conf.d/00-dotfiles.fish、短縮入力は conf.d/abbr.fish。
# プラグインは fish_plugins に書き、fisher で入れる (`fisher update`)。
#
# ツールが入っていない環境 (共有サーバーで mise の一部が入らなかった等) でも
# シェルが壊れないよう、外部コマンドに依存する行は `command -q` で囲む。
# ─────────────────────────────────────────────────────────────
status is-interactive; or return

set -gx LANG en_US.UTF-8

# 起動時の "Welcome to fish" を消す。pure のプロンプトを 1 行目から始めたいため。
# fish は universal 変数として fish_greeting を持つことがあるが、global が優先される。
set -g fish_greeting ""

# ─── 暗すぎる文字色の底上げ (黒背景対策) ───
#
# fish と pure は「控えめな情報」に brblack を割り当てる。Catppuccin Mocha だと
# brblack = #585b70 で、背景 #1e1e2e とのコントラスト比は 1.6:1 しかなく、
# プロンプトの git 情報や入力補完のゴースト表示がほぼ読めない。
# 暗い既定値だけを灰色系の実値に差し替える (WCAG AA 4.5:1 は満たす)。
# pure は universal 変数へ既定値を入れるが、global が優先されるので上書きできる。
set -g pure_color_mute a6adc8                 # subtext0  7.4:1。git ブランチ名など
set -g fish_color_autosuggestion 9399b2       # overlay2  5.8:1
set -g fish_color_comment 9399b2
set -g fish_pager_color_description a6adc8
set -g fish_pager_color_selected_background --background=45475a

# ─── alias ───
# 入っていないコマンドに alias すると素の ls まで使えなくなるので、あるときだけ。
if command -q eza
    alias ls 'eza --icons'
    alias ll 'eza -la --icons --git'
    alias la 'eza -a --icons'
    alias lt 'eza --tree --icons --level=2'
end
command -q bat; and alias cat bat
command -q rg; and alias grep rg
if command -q nvim
    # スクリプト中の `vim ...` は素通りしてシステムの vim に落ちる (alias なので)
    alias vi nvim
    alias vim nvim
end

# ─── fzf ───
# 黒背景で沈む要素 (件数表示・枠線・選択行) だけ明るくする。bg は指定しない。
# WezTerm 側で背景を半透明にしているため、塗り潰すと fzf の範囲だけ透過が切れる。
set -gx FZF_DEFAULT_OPTS "--height 40% --layout=reverse --border --color=info:#a6adc8,border:#7f849c,header:#a6adc8,bg+:#45475a,fg+:#cdd6f4"

# 各ツール公式のシェル統合。fzf.fish プラグイン (conf.d) より後に読まれるので、
# ctrl+r などの重なるキーは fzf 本体の統合が勝つ (Home Manager 時代と同じ順序)。
command -q fzf; and fzf --fish | source
command -q zoxide; and zoxide init fish | source
command -q direnv; and direnv hook fish | source

# gwq のシェル統合 (`gwq cd` で今のシェルを動かす関数)。
# `gwq completion fish` は cd.launch_shell = false のときだけ統合部分を吐くので、
# ~/.config/gwq/config.toml を置いた後に install.sh post が生成しておく。
# 毎回 `gwq completion fish | source` しないのは起動のたびに 20ms ほど掛かるため。
test -r $HOME/.local/share/dotfiles/gwq.fish; and source $HOME/.local/share/dotfiles/gwq.fish

# ─── SSH agent ───
#
# 1. WSL: 生きた agent (SSH 転送など) が無ければ Windows 側 agent の中継を使う。
#    中継ソケットは ~/.config/systemd/user/wsl-ssh-agent-relay.service が作る。
#    WSL 以外ではソケットが無いので何も起きない。
if not test -S "$SSH_AUTH_SOCK"; and test -S $HOME/.ssh/agent.sock
    set -gx SSH_AUTH_SOCK $HOME/.ssh/agent.sock
end

# 2. herdr のペインでも agent forwarding を生かす。
#    herdr サーバは起動時の環境変数を持ち続けるので、SSH を張り直すとペインの
#    SSH_AUTH_SOCK は消えた古いソケットを指したままになる (herdr に tmux の
#    update-environment 相当は無い)。そこで herdr の外のシェルが生きたソケットを
#    固定パス ~/.ssh/ssh_auth_sock に張り直し、herdr の中は常にそこを見る。
#    HERDR_ENV で分けるのは、herdr 内のシェルが継承した古い値で上書きしないため。
if set -q HERDR_ENV
    set -gx SSH_AUTH_SOCK $HOME/.ssh/ssh_auth_sock
else if test -S "$SSH_AUTH_SOCK"; and test "$SSH_AUTH_SOCK" != "$HOME/.ssh/ssh_auth_sock"
    test -d $HOME/.ssh; or mkdir -m 700 $HOME/.ssh
    ln -sf "$SSH_AUTH_SOCK" "$HOME/.ssh/ssh_auth_sock"
end

# ─── `herdr session attach/stop/delete <Tab>` でセッション名を補完する ───
# herdr 同梱の補完はサブコマンド名しか知らず、<NAME> がファイル名補完に落ちる。
# completions/herdr.fish に置かないのは、補完ファイルはコマンド名で先勝ち探索され、
# 同梱補完が丸ごと隠れるため。complete の追加定義は同梱補完と共存する。
complete -c herdr \
    -n '__fish_seen_subcommand_from session; and __fish_seen_subcommand_from attach stop delete' \
    -f -a '(__herdr_session_names)'
