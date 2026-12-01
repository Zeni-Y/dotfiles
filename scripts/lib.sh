# shellcheck shell=bash
# install.sh と scripts/*.sh が共通で使う関数。単体では実行しない。

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[0;32m✓\033[0m %s\n' "$*"; }
warn() { printf '\033[0;33m!\033[0m %s\n' "$*" >&2; }
err()  { printf '\033[0;31m✗\033[0m %s\n' "$*" >&2; }
die()  { err "$@"; exit 1; }

is_darwin() { [ "$(uname -s)" = Darwin ]; }

# WSL1 / WSL2 のどちらでも /proc/version に microsoft が入る
is_wsl() { grep -qi microsoft /proc/version 2>/dev/null; }

has() { command -v "$1" >/dev/null 2>&1; }

# packages/*.txt を読む。# 以降はコメント、空白区切りで複数書いてもよい
read_list() {
    sed -e 's/#.*//' "$1" | tr -s ' \t' '\n' | sed '/^$/d'
}
