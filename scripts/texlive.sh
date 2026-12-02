#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────
# root 無しで TeX Live を ~/.local/texlive に入れる (日本語 LaTeX 用)
#
# root があるなら `./install.sh system` (apt の tex グループ) の方が手軽。こちらは
# 共有サーバーのように apt が使えない環境のためのもの。TeX Live 公式の install-tl は
# 最初から root 無しでホーム配下に入れる使い方を想定している。
#
# scheme-full (5GB 級) ではなく、旧 home/cli/texlive.nix と同じ collection だけ入れる:
#   collection-langjapanese      platex / uplatex / pbibtex / mendex / 和文フォント
#   collection-latexrecommended / collection-latexextra (ulem など)
#   collection-fontsrecommended / collection-mathscience (amsmath など)
#   latexmk
#
# PATH は ~/.config/fish/conf.d/00-dotfiles.fish と ~/.config/dotfiles/bashrc が
# ~/.local/texlive/bin/* を足す。latexmk の既定 (platex ルート) は ~/.latexmkrc。
#
# 依存: perl / curl / tar (どれも大抵の共有サーバーにある)。所要 20〜40 分。
# ─────────────────────────────────────────────────────────────
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/lib.sh source-path=SCRIPTDIR/..
. "$root/scripts/lib.sh"

prefix="$HOME/.local/texlive"
mirror="${TEXLIVE_MIRROR:-https://mirror.ctan.org/systems/texlive/tlnet}"

if [ -d "$prefix/bin" ]; then
    ok "既に入っている: $prefix (更新は tlmgr update --self --all)"
    exit 0
fi
for c in perl curl tar; do has "$c" || die "$c が無い"; done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

log "install-tl を取得する ($mirror)"
curl -fsSL "$mirror/install-tl-unx.tar.gz" | tar -xz -C "$tmp" --strip-components=1

# 年号入りのディレクトリ (~/.local/texlive/2025) にしないのは、PATH の設定を
# 毎年書き換えずに済ませるため。年を跨ぐ更新は消して入れ直す (TeX Live の流儀)。
cat >"$tmp/texlive.profile" <<EOF
selected_scheme scheme-basic
TEXDIR $prefix
TEXMFLOCAL $prefix/texmf-local
TEXMFSYSVAR $prefix/texmf-var
TEXMFSYSCONFIG $prefix/texmf-config
TEXMFHOME $HOME/texmf
TEXMFVAR $HOME/.texlive/texmf-var
TEXMFCONFIG $HOME/.texlive/texmf-config
instopt_adjustpath 0
instopt_adjustrepo 1
tlpdbopt_autobackup 0
tlpdbopt_install_docfiles 0
tlpdbopt_install_srcfiles 0
collection-langjapanese 1
collection-latexrecommended 1
collection-latexextra 1
collection-fontsrecommended 1
collection-mathscience 1
EOF

log "install-tl を実行する (20〜40 分)"
perl "$tmp/install-tl" --no-interaction --profile="$tmp/texlive.profile" --location "$mirror"

tlmgr=$(echo "$prefix"/bin/*/tlmgr)
"$tlmgr" install latexmk

ok "入った: $prefix。新しいシェルを開くと PATH に載る"
