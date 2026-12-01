# ─────────────────────────────────────────────────────────────
# 短縮入力 (abbreviation)
#
# alias ではなく abbr にしている。スペース / Enter で展開されるので、
#   - 画面にも履歴にも展開後のコマンドが残る
#   - 展開後にその場でオプションを足したり消したりできる
#   - 補完は展開後のコマンドに対して効く
# 一覧は `abbr --show`。詳しくは docs/shell/fish-abbr.md。
# ─────────────────────────────────────────────────────────────
status is-interactive; or return

# ─── dotfiles ───
# install.sh は何度実行してもよい。symlink なので設定の編集自体は即反映され、
# 要るのはファイルを足したとき (link) とツールを足したとき (tools) だけ。
abbr -a dfi '$DOTFILES_DIR/install.sh'
abbr -a dfc '$DOTFILES_DIR/install.sh check'
# 上げた版へ ~/.local/bin の symlink を張り直すところまで (install.sh tools) が 1 セット
abbr -a mu 'mise upgrade; and $DOTFILES_DIR/install.sh tools'
abbr -a mo 'mise outdated'

# ─── git ───
abbr -a gst 'git status --short --branch'
abbr -a gd 'git diff'
abbr -a gds 'git diff --staged'
abbr -a gl 'git log --oneline --graph --decorate --max-count=20'
abbr -a ga 'git add'
abbr -a gaa 'git add --all'
abbr -a gc 'git commit'
# % の位置にカーソルが来るので、展開後そのままメッセージを打てる
abbr -a gcm --set-cursor 'git commit -m "%"'
abbr -a gca 'git commit --amend'
# checkout ではなく switch / restore を既定にする (checkout の曖昧さを避ける)
abbr -a gb 'git branch'
abbr -a gsw 'git switch'
abbr -a gswc 'git switch --create'
# --prune: 消えたリモートブランチの追跡参照が残ると `git branch -a` が読めなくなる
abbr -a gf 'git fetch --prune'
abbr -a gp 'git push'
abbr -a gpl 'git pull'
abbr -a grb 'git rebase'
abbr -a lg lazygit

# ─── herdr ───
# `hd` という名前のコマンドは PATH 上に無い (hexdump の hd は入れていない) ので衝突しない
abbr -a hd herdr
abbr -a hdl 'herdr session list'
abbr -a hda 'herdr session attach'
# 設定を足したあとに不明キーが無いか確かめる
abbr -a hdc 'herdr config check'

# ─── 1Password ───
# op は $SHELL を見て fish 用の set コマンドを吐くので eval ではなく source で読む
abbr -a opsi 'op signin | source'
abbr -a opw 'op whoami'
# .env.op (KEY=op://... の一覧) をその場限りの環境変数として子プロセスに渡す
abbr -a opr 'op run --env-file=.env.op --'

# ─── LaTeX ───
# 既定 (~/.latexmkrc) が platex ルートなので -pdfdvi は付けなくてよい
abbr -a lmk latexmk
# 中間ファイル (aux / dvi / log) を消す。-C にすると pdf まで消える
abbr -a lmkc 'latexmk -c'
