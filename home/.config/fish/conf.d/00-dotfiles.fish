# ─────────────────────────────────────────────────────────────
# PATH と環境変数 (対話・非対話のどちらの fish でも効かせたいもの)
#
# conf.d は config.fish より先に、ファイル名順に読まれる。fisher で入れた
# プラグインの conf.d より先に PATH を揃えておきたいので 00- を付けている。
# ─────────────────────────────────────────────────────────────

# mise で入れたツールも install.sh tools が実体を ~/.local/bin に symlink するので、
# PATH に足すのはここ 1 か所だけ。mise の shims (コマンドのたびに mise を挟む) も
# `mise activate` (プロンプトのたびに mise を走らせ、ツールの数だけ PATH を足す) も使わない。
# 実行時に mise が一切起動しないので、非対話の fish でも同じツールが同じ速さで見える。
fish_add_path --global --move --prepend $HOME/.local/bin

# root 無しで入れた TeX Live (scripts/texlive.sh)。apt 版と両方あれば apt 版より後ろ。
for d in $HOME/.local/texlive/bin/*
    fish_add_path --global --append $d
end

# install.sh env が user.env から生成する (DOTFILES_DIR / WINDOWS_USER)
test -r $HOME/.config/dotfiles/env; and source $HOME/.config/dotfiles/env

set -gx EDITOR nvim
set -gx VISUAL nvim

# clone 先。gwq の worktree.basedir (~/.config/gwq/config.toml) と同じ値にすること。
# 揃えると `ghq list` に本体と worktree の両方が並び、dev から一つの UI で行き来できる。
set -gx GHQ_ROOT $HOME/ghq

# Claude Code の自己更新を止める。バージョンは mise が持っているので、
# 勝手に入れ替わると `mise ls` の表示と実体がずれる。更新は `mu` (mise upgrade + install.sh tools)。
set -gx DISABLE_AUTOUPDATER 1
