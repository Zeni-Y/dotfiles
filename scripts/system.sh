#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────
# L0: root が要るパッケージの不足を調べ、入れ方を表示する
#
#   scripts/system.sh                  # base の不足を表示するだけ (何も変えない)
#   scripts/system.sh office tex       # 任意のグループも調べる
#   scripts/system.sh --apply [...]    # 実際に入れる (sudo を使う。人間が実行する)
#
# グループ (packages/ の一覧):
#   base    apt.txt         コンパイラ・ロケール・python3・socat など
#   office  apt-office.txt  LibreOffice と日本語フォント (pptx を PDF にして確かめる)
#   tex     apt-tex.txt     日本語 LaTeX。root が無いなら scripts/texlive.sh
#
# macOS は packages/Brewfile (WezTerm 本体とフォント)。グループの指定は無視する。
#
# root が無い環境 (共有サーバー) では使わない。L1〜L3 (./install.sh) だけで
# 足りない分は ./install.sh check が一覧で出すので、その機能は諦める。
# ─────────────────────────────────────────────────────────────
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=scripts/lib.sh source-path=SCRIPTDIR/..
. "$root/scripts/lib.sh"

apply=0
groups=()
for arg in "$@"; do
    case $arg in
        --apply) apply=1 ;;
        -h|--help) sed -n '2,/^set -euo/{/^set -euo/d;s/^# \{0,1\}//;p;}' "$0"; exit 0 ;;
        base|office|tex) groups+=("$arg") ;;
        *) die "知らない引数: $arg" ;;
    esac
done
[ ${#groups[@]} -gt 0 ] || groups=(base)

if is_darwin; then
    has brew || die "Homebrew が無い (https://brew.sh)。WezTerm とフォントを手で入れるなら不要"
    if brew bundle check --file "$root/packages/Brewfile" >/dev/null; then
        ok "packages/Brewfile は揃っている"
    elif [ "$apply" = 1 ]; then
        brew bundle --file "$root/packages/Brewfile"
    else
        warn "packages/Brewfile に足りないものがある。入れるなら:"
        echo "    brew bundle --file $root/packages/Brewfile"
    fi
    exit 0
fi

if ! has apt-get; then
    warn "apt が無い。packages/apt*.txt を参考に、そのディストリのパッケージマネージャで入れる"
    warn "root が無いならこの層は飛ばしてよい (./install.sh check で何が欠けるか分かる)"
    exit 0
fi

pkgs=()
for g in "${groups[@]}"; do
    case $g in
        base) list="$root/packages/apt.txt" ;;
        *) list="$root/packages/apt-$g.txt" ;;
    esac
    while IFS= read -r p; do pkgs+=("$p"); done < <(read_list "$list")
done

missing=()
for p in "${pkgs[@]}"; do
    dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed' || missing+=("$p")
done

if [ ${#missing[@]} -eq 0 ]; then
    ok "揃っている: ${groups[*]}"
    exit 0
fi

sudo=sudo
[ "$(id -u)" = 0 ] && sudo=

if [ "$apply" = 1 ]; then
    $sudo apt-get update
    $sudo apt-get install -y "${missing[@]}"
else
    warn "足りない (${groups[*]}): ${missing[*]}"
    echo "入れるなら (root が要る):"
    echo "    ${sudo:+$sudo }apt-get install -y ${missing[*]}"
    echo "    # または: scripts/system.sh --apply ${groups[*]}"
fi
