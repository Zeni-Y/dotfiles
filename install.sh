#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────
# dotfiles の入口。何度実行してもよい。
#
#   ./install.sh            # 対話式。段階ごとに何をするかを見せ、確認しながら進む
#   ./install.sh -y         # 確認せず、root の要らない段階 (link tools post) を通す
#   ./install.sh link ...   # 段階を選んで実行する (段階の確認はしない。日々の運用向け)
#
# 段階:
#   system  root が要るもの (packages/apt*.txt) を apt で入れる。sudo を使うので、
#           対話で y と答えたときだけ入れる。それ以外は足りないものを表示するだけ
#   link    home/ を ~/ にファイル単位で symlink し、~/.bashrc に 1 行足し、
#           user.env から ~/.config/git/local と ~/.config/dotfiles/env を作る
#   tools   mise を入れ、~/.config/mise/config.toml のツールを入れて ~/.local/bin に
#           symlink する (mise upgrade の後もこれで張り直す)
#   post    fish プラグイン・gwq の fish 統合・LazyVim starter・Codex の AGENTS.md
#   check   足りないものと、張られていない symlink を表示する (何も変えない)
#
# 端末から実行していないとき (Docker のビルドなど) は -y と同じになる。
#
# オプション:
#   -y, --yes     確認しない
#   -f, --force   worktree からでも実行する (symlink の先が worktree になる)
# ─────────────────────────────────────────────────────────────
# メッセージ中の ~ は表示用 (展開させたいわけではない)
# shellcheck disable=SC2088
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib.sh
. "$DOTFILES_DIR/scripts/lib.sh"

# 新しいマシンに最初に入る mise の版。以降の更新は `mise self-update`。
# 上げるときは https://github.com/jdx/mise/releases の版に書き換える
# (sha256 は同じリリースの SHASUMS256.txt と照合するので、ここには書かない)。
MISE_VERSION=2026.11.16
MISE_BIN="$HOME/.local/bin/mise"

# この後の手順 (post / check) で、いま入れたツールを見つけられるようにする
export PATH="$HOME/.local/bin:$PATH"

# ─── 対話 ────────────────────────────────────────────────────

interactive=0   # 端末から実行していて、-y が無い
wizard=0        # 段階を指定せずに実行した (対話式の通し)

# 質問して y なら 0 を返す。対話でないときは聞かずに既定値 (Y / N) で答える
confirm() {
    local q=$1 def=$2 ans
    if [ "$interactive" = 0 ]; then
        [ "$def" = Y ]
        return
    fi
    if [ "$def" = Y ]; then printf '    %s [Y/n] ' "$q"; else printf '    %s [y/N] ' "$q"; fi
    read -r ans || ans=
    case ${ans:-$def} in [Yy]*) return 0 ;; *) return 1 ;; esac
}

# ─── system ──────────────────────────────────────────────────
#
# 入れるのは root が要るものだけ。root の無い共有サーバーでは入れられないので、
# 足りないものを表示して、その機能は諦める (残りの段階は root 無しで進む)。

declare -A GROUP_DESC=(
    [base]="コンパイラ・ロケール・python3 など"
    [office]="任意: LibreOffice と日本語フォント。pptx の見た目を確かめる"
    [tex]="任意: 日本語 LaTeX。root が無いなら scripts/texlive.sh"
)

step_system() {
    if ! has apt-get; then
        warn "apt が無い。packages/apt*.txt を参考に、そのディストリのパッケージマネージャで入れる"
        return 0
    fi
    local sudo=sudo updated=0 groups=(base) f g list p
    [ "$(id -u)" = 0 ] && sudo=
    # 任意のグループは packages/apt-<group>.txt を置けば増える
    for f in "$DOTFILES_DIR"/packages/apt-*.txt; do
        f=${f##*/apt-}
        groups+=("${f%.txt}")
    done
    for g in "${groups[@]}"; do
        case $g in base) list="$DOTFILES_DIR/packages/apt.txt" ;; *) list="$DOTFILES_DIR/packages/apt-$g.txt" ;; esac
        local missing=()
        while IFS= read -r p; do
            dpkg-query -W -f='${Status}' "$p" 2>/dev/null | grep -q 'install ok installed' || missing+=("$p")
        done < <(read_list "$list")
        if [ ${#missing[@]} -eq 0 ]; then
            ok "$g: 揃っている"
            continue
        fi
        warn "$g (${GROUP_DESC[$g]:-任意}) に足りない: ${missing[*]}"
        if [ -n "$sudo" ] && ! has sudo; then
            echo "    sudo が無いので入れられない (その機能は諦める)"
        elif confirm "sudo apt-get install で入れる?" N; then
            if { [ "$updated" = 1 ] || $sudo apt-get update; } && $sudo apt-get install -y "${missing[@]}"; then
                updated=1
                ok "$g を入れた"
            else
                warn "$g を入れられなかった (sudo の権限が無い?)。その機能は諦めて先へ進む"
            fi
        else
            echo "    入れるなら: ${sudo:+$sudo }apt-get install -y ${missing[*]}"
        fi
    done
}


# ─── link ────────────────────────────────────────────────────
#
# ディレクトリごとではなくファイル単位で張る。~/.config/fish/ や ~/.claude/ には
# ツール自身が書くファイル (fish_variables / settings.json / projects/) が同居するので、
# ディレクトリを丸ごとリポジトリに向けると、それらがリポジトリに混ざる。

changed=0

home_files() { find "$DOTFILES_DIR/home" -type f -print0; }

# 退避先。1 回の実行で 1 ディレクトリにまとめ、元の相対パスのまま置く。以前のように
# *.pre-dotfiles を元の場所の隣に置くと、古いファイルがホームのあちこちに散らばって残る。
# 中身を確かめたらディレクトリごと消してよい
BACKUP_DIR="$HOME/.local/share/dotfiles/backup/$(date +%Y%m%d-%H%M%S)"

backup() {
    local dst=$1 bak
    bak="$BACKUP_DIR/${dst#"$HOME"/}"
    mkdir -p "$(dirname "$bak")"
    mv "$dst" "$bak"
    warn "退避した: ${dst/#"$HOME"/\~} → ${bak/#"$HOME"/\~}"
}

# 親ディレクトリのどこかが symlink だと、その先 (別の dotfiles 管理ツールの置き場など) に
# 書き込むことになる。ファイル単位で張る前提が崩れるので止める。
assert_real_dir() {
    local d=$1
    while [ "$d" != "$HOME" ] && [ "$d" != / ]; do
        if [ -L "$d" ]; then
            die "$d が symlink になっている (→ $(readlink "$d"))。退避してから再実行する"
        fi
        d=$(dirname "$d")
    done
}

link_one() {
    local src=$1 dst=$2
    if [ -L "$dst" ] && [ "$(readlink "$dst")" = "$src" ]; then
        return 0
    fi
    assert_real_dir "$(dirname "$dst")"
    mkdir -p "$(dirname "$dst")"
    if [ -L "$dst" ]; then
        # 別の場所 (別のチェックアウトなど) を指す symlink は張り替える
        rm -f "$dst"
    elif [ -e "$dst" ]; then
        backup "$dst"
    fi
    ln -s "$src" "$dst"
    changed=$((changed + 1))
}

# リポジトリから消したファイルへの symlink を掃除する。~/ 全体は走査せず、~/ の直下と、
# home/ の最上位にあるディレクトリ (~/.config など) の下を深さを区切って見る。
# home/ に今あるディレクトリだけを見ると、ディレクトリごと消したもの
# (~/.config/systemd/ など) の symlink が切れたまま残る。
prune_dangling() {
    local top link
    while IFS= read -r -d '' link; do
        [ -e "$link" ] && continue
        rm -f "$link"
        warn "消えたファイルへの symlink を削除した: $link"
    done < <(
        find "$HOME" -maxdepth 1 -type l -lname "$DOTFILES_DIR/home/*" -print0
        for top in "$DOTFILES_DIR"/home/*/ "$DOTFILES_DIR"/home/.[!.]*/; do
            top=$(basename "$top")
            if [ -d "$HOME/$top" ]; then
                find "$HOME/$top" -maxdepth 4 -type l -lname "$DOTFILES_DIR/home/*" -print0
            fi
        done
    )
}

step_link() {
    local src
    while IFS= read -r -d '' src; do
        link_one "$src" "$HOME/${src#"$DOTFILES_DIR/home/"}"
    done < <(home_files)
    prune_dangling
    ok "home/ → ~/: ${changed} 件を張った (張り済みのものは触っていない)"
    setup_bashrc
    write_user_env
}

# ~/.bashrc 全体は奪わず 1 行だけ足す。共有サーバーでは管理者が配った .bashrc に
# `module load` などが書かれていることがあり、置き換えると壊れるため。

append_once() {
    local file=$1 line=$2
    if [ -L "$file" ] && [ ! -w "$file" ]; then
        die "$file が書き込めない symlink (→ $(readlink "$file"))。退避してから再実行する"
    fi
    if ! grep -qxF "$line" "$file" 2>/dev/null; then
        printf '\n%s\n' "$line" >>"$file"
        ok "$file に 1 行足した"
    fi
}

setup_bashrc() {
    # 参照先の無い symlink (以前の dotfiles 管理ツールの名残) は「無い」扱いなのに、
    # cp も追記も symlink 越しに失敗する。退避してから作り直す
    local rc
    for rc in .bashrc .bash_profile .bash_login .profile; do
        if [ -L "$HOME/$rc" ] && [ ! -e "$HOME/$rc" ]; then backup "$HOME/$rc"; fi
    done

    # ~/.bashrc が無いとき (最小構成のコンテナなど) はディストリ既定の中身から始める
    if [ ! -e "$HOME/.bashrc" ] && [ -r /etc/skel/.bashrc ]; then
        cp /etc/skel/.bashrc "$HOME/.bashrc"
        ok "~/.bashrc を /etc/skel から作った"
    fi
    # shellcheck disable=SC2016
    append_once "$HOME/.bashrc" '[ -r "$HOME/.config/dotfiles/bashrc" ] && . "$HOME/.config/dotfiles/bashrc"  # dotfiles'

    # ログインシェル (ssh で入った直後) の bash は ~/.bashrc を直接は読まない。
    # ~/.bash_profile → ~/.bash_login → ~/.profile の最初に見つかったものだけを読むので、
    # そこから ~/.bashrc に繋がっていることを保証する。
    if [ -e "$HOME/.bash_profile" ]; then
        # shellcheck disable=SC2016
        grep -q bashrc "$HOME/.bash_profile" ||
            append_once "$HOME/.bash_profile" '[ -r "$HOME/.bashrc" ] && . "$HOME/.bashrc"  # dotfiles'
    elif [ ! -e "$HOME/.bash_login" ] && [ ! -e "$HOME/.profile" ]; then
        if [ -r /etc/skel/.profile ]; then
            cp /etc/skel/.profile "$HOME/.profile"
        else
            # shellcheck disable=SC2016
            printf '%s\n' '[ -n "$BASH_VERSION" ] && [ -r "$HOME/.bashrc" ] && . "$HOME/.bashrc"' >"$HOME/.profile"
        fi
        ok "~/.profile を作った (ログインシェルから ~/.bashrc を読むため)"
    fi
}

# user.env (個人情報) から、git と シェルが読むファイルを生成する
write_user_env() {
    local src="$DOTFILES_DIR/user.env"
    [ -r "$src" ] || die "$src が無い"
    local GIT_NAME='' GIT_EMAIL='' GITHUB_USER=''
    # shellcheck disable=SC1090
    . "$src"

    if has git; then
        # git config --file はキー単位で書き換えるので、手で足した設定 (署名鍵など) は残る
        local gitlocal="$HOME/.config/git/local"
        mkdir -p "$(dirname "$gitlocal")"
        git config --file "$gitlocal" user.name "$GIT_NAME"
        git config --file "$gitlocal" user.email "$GIT_EMAIL"
        git config --file "$gitlocal" ghq.user "$GITHUB_USER"
        ok "$gitlocal ($GIT_NAME <$GIT_EMAIL>)"
    else
        warn "git が無いので ~/.config/git/local を作れなかった (./install.sh system)"
    fi

    # bash と fish のどちらからも source できる形にする
    # (fish にも `export KEY=VALUE` を受け付ける関数がある)
    local envfile="$HOME/.config/dotfiles/env"
    mkdir -p "$(dirname "$envfile")"
    {
        echo "# install.sh link が生成した。直接編集せず user.env を直して ./install.sh link"
        printf "export DOTFILES_DIR='%s'\n" "$DOTFILES_DIR"
    } >"$envfile.tmp"
    mv "$envfile.tmp" "$envfile"
    ok "$envfile"
}

# ─── tools ───────────────────────────────────────────────────

# musl 版は静的リンクなので、glibc の古い共有サーバーでも動く
mise_platform() {
    case "$(uname -s)-$(uname -m)" in
        Linux-x86_64) echo linux-x64-musl ;;
        Linux-aarch64 | Linux-arm64) echo linux-arm64-musl ;;
        *) die "mise の配布物が無い環境: $(uname -s) $(uname -m)" ;;
    esac
}

# 公式の `curl https://mise.run | sh` は使わず、リリースのバイナリを直接取って
# SHASUMS256.txt と照合する。何が入るのかをこのファイルだけで追えるようにするため。
install_mise() {
    if [ -x "$MISE_BIN" ]; then
        # 以前に入れた古い mise は config.toml の書き方 (platforms.*.asset_pattern や
        # npm.package_manager) を知らないことがある。ここに書いた版より古ければ入れ替える。
        # 新しいもの (mise self-update 済み) はそのまま使う
        local cur
        cur=$("$MISE_BIN" --version 2>/dev/null | cut -d' ' -f1 || true)
        if [ "$(printf '%s\n%s\n' "$cur" "$MISE_VERSION" | sort -V | head -1)" = "$MISE_VERSION" ]; then
            ok "mise: $("$MISE_BIN" --version) (更新は mise self-update)"
            return
        fi
        warn "mise ${cur:-(壊れている)} は古いので ${MISE_VERSION} に入れ替える"
    fi
    has curl || die "curl が無い (./install.sh system)"
    local asset tmp base expected actual
    asset="mise-v${MISE_VERSION}-$(mise_platform)"
    base="https://github.com/jdx/mise/releases/download/v${MISE_VERSION}"
    tmp=$(mktemp -d)
    log "mise ${MISE_VERSION} を取得する ($asset)"
    curl -fsSL -o "$tmp/$asset" "$base/$asset"
    curl -fsSL -o "$tmp/SHASUMS256.txt" "$base/SHASUMS256.txt"
    expected=$(awk -v a="./$asset" '$2 == a { print $1 }' "$tmp/SHASUMS256.txt")
    actual=$(sha256sum "$tmp/$asset" | cut -d' ' -f1)
    if [ -z "$expected" ] || [ "$expected" != "$actual" ]; then
        rm -rf "$tmp"
        die "mise の sha256 が一致しない (expected=${expected:-なし} actual=$actual)"
    fi
    mkdir -p "$(dirname "$MISE_BIN")"
    install -m 755 "$tmp/$asset" "$MISE_BIN"
    rm -rf "$tmp"
    ok "mise: $("$MISE_BIN" --version)"
}

# mise は版の解決に GitHub API を叩く。未認証だと 1 時間 60 回までで、
# ツールが 30 個あると初回で使い切ることがある。gh にログイン済みならその token を借りる。
use_gh_token() {
    [ -n "${GITHUB_TOKEN:-}" ] && return 0
    has gh && gh auth token >/dev/null 2>&1 || return 1
    GITHUB_TOKEN=$(gh auth token)
    export GITHUB_TOKEN
}

# 一部が入らなくても残りは使えるので、失敗は warn で済ませて先へ進む
mise_install() {
    if (cd "$HOME" && "$MISE_BIN" install --yes); then
        ok "mise install"
    else
        warn "入らなかったツールがある。\`mise ls\` で確認し、その環境で要らなければ放っておいてよい"
        return 1
    fi
}

step_tools() {
    install_mise
    [ -e "$HOME/.config/mise/config.toml" ] || die "~/.config/mise/config.toml が無い。先に ./install.sh link"
    use_gh_token || warn "GITHUB_TOKEN が無い。API の回数制限で失敗したら、後で GitHub にログインしてやり直せる"

    local all=1
    mise_install || all=0
    link_tools

    # 初回は gh がまだ無いので token を借りられない。入った gh でログインすれば、
    # 回数制限で落ちたツールを入れ直せる (ログインは push にも要る)。
    if [ "$wizard" = 1 ] && has gh && ! gh auth token >/dev/null 2>&1 &&
        confirm "GitHub にログインする? (push と、ツール取得の回数制限の回避に使う)" N; then
        if gh auth login && [ "$all" = 0 ] && use_gh_token; then
            mise_install || true
            link_tools
        fi
    fi
    install_agy
}

# Antigravity CLI (agy)。mise のレジストリにも GitHub Releases にも無く、Google の配布サーバーにある。
# 公式の `curl ... | bash` と同じマニフェスト (版・URL・sha512) を読んで入れるが、最後の
# `agy install` (シェルの rc に PATH を書き足す) は走らせない。PATH は ~/.local/bin で足りている。
# 静的リンクの musl 版を選ぶ (古い glibc の共有サーバーでも動かすため)。
#
# 入れるのは無いときだけ。以降の更新は agy 自身の更新機能に任せる (mise の管理外なので、
# claude や codex と違って版の表示と実体がずれる心配が無い)。
AGY_MANIFEST_BASE="https://antigravity-cli-auto-updater-974169037036.us-central1.run.app/manifests"

install_agy() {
    local dst="$HOME/.local/bin/agy" arch platform manifest url sha tmp
    [ -e "$dst" ] && { ok "agy (入れ済み。更新は agy 自身が行う)"; return; }
    case $(uname -m) in x86_64 | amd64) arch=amd64 ;; arm64 | aarch64) arch=arm64 ;; *) warn "agy: 未対応の CPU"; return ;; esac
    platform="linux_${arch}_musl"

    # 一部が入らなくても残りは使えるので、失敗は warn で済ませる (mise install と同じ扱い)
    if ! manifest=$(curl -fsSL "$AGY_MANIFEST_BASE/$platform.json"); then
        warn "agy: マニフェストを取れなかった ($platform)。後で ./install.sh tools"
        return
    fi
    url=$(printf '%s' "$manifest" | sed -n 's/.*"url"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
    sha=$(printf '%s' "$manifest" | sed -n 's/.*"sha512"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
    [ -n "$url" ] && [ -n "$sha" ] || { warn "agy: マニフェストを読めなかった"; return; }

    tmp=$(mktemp -d)
    if ! curl -fsSL -o "$tmp/payload" "$url"; then
        warn "agy: ダウンロードに失敗した"
        rm -rf "$tmp"
        return
    fi
    if [ "$(sha512sum "$tmp/payload" | cut -d' ' -f1)" != "$sha" ]; then
        rm -rf "$tmp"
        warn "agy: sha512 が合わないので入れなかった"
        return
    fi
    # 配布物は tar.gz (中身は antigravity という名前の 1 ファイル) か、バイナリそのもの
    if tar -tzf "$tmp/payload" >/dev/null 2>&1; then
        tar -xzf "$tmp/payload" -C "$tmp" antigravity
        mv "$tmp/antigravity" "$dst"
    else
        mv "$tmp/payload" "$dst"
    fi
    chmod +x "$dst"
    rm -rf "$tmp"
    ok "agy: $(printf '%s' "$manifest" | sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p') ($platform)"
}

# mise で入れたツールの実体を ~/.local/bin に symlink する。
#
# shims (~/.local/share/mise/shims) も `mise activate` も使わないのは、どちらも
# 実行のたび / プロンプトのたびに mise 本体 (180MB 級のバイナリ) を起動するため。
# 実測では rg 1 回が 1ms → shims 経由で 17ms、activate は fish の起動に +28ms、
# プロンプトごとに +10〜16ms だった。symlink なら実行時に mise は一切起動せず、
# PATH も ~/.local/bin の 1 か所で済む。
#
# `mise bin-paths` の多くは installs/<tool>/latest/... (最新版を指す symlink) なので
# `mise upgrade` で自動的に追従するが、版番号入りのパスを返すツールもある
# (ripgrep の .mise-bins など)。だから upgrade の後は毎回これを走らせ直す。
link_tools() {
    local bindir="$HOME/.local/bin" installs="$HOME/.local/share/mise/installs"
    local dir exe dst cur n=0
    mkdir -p "$bindir"
    while IFS= read -r dir; do
        for exe in "$dir"/*; do
            [ -x "$exe" ] && [ ! -d "$exe" ] || continue
            dst="$bindir/${exe##*/}"
            cur=$(readlink "$dst" 2>/dev/null || true)
            [ "$cur" = "$exe" ] && continue
            # 張り替えてよいのは「mise の別の版を指す symlink」か「何も無い」ときだけ。
            # hiraku (dotfiles の symlink) や手で置いたファイルは触らない。
            # 例外は Claude Code 公式インストーラが置いた claude (~/.local/share/claude/versions/ を指す)。
            # 自動更新を止めている (DISABLE_AUTOUPDATER) ので、残すと古い版が mise の版より先に使われ続ける
            if [ -e "$dst" ] || [ -L "$dst" ]; then
                case $cur in
                    "$installs"/* | "$HOME/.local/share/claude/versions/"*) ;;
                    *) warn "$dst は mise 以外のファイルなので張らなかった (→ ${cur:-実ファイル})"; continue ;;
                esac
            fi
            ln -sfn "$exe" "$dst"
            n=$((n + 1))
        done
    done < <(cd "$HOME" && "$MISE_BIN" bin-paths)

    # `mise prune` などで消えた版を指したままの symlink を掃除する
    for dst in "$bindir"/*; do
        [ -L "$dst" ] && [ ! -e "$dst" ] || continue
        case $(readlink "$dst") in
            "$installs"/*) rm -f "$dst" ;;
        esac
    done
    ok "~/.local/bin に mise のツールを ${n} 件張った (張り済みのものは触っていない)"
}

# ─── post ────────────────────────────────────────────────────

# ~/.config/fish の functions / conf.d / completions にある、dotfiles (symlink) にも fisher にも
# 管理されていないファイルを退避する。chezmoi や手作業で置いた古いプラグインのコピーが残っていると、
# fisher が同名ファイルとの衝突でそのプラグインを入れられない (共有サーバーで実際に起きた)。
# そのマシンで funcsave した関数も退避されるので、残したいものは home/.config/fish/functions/ に
# 取り込んで全マシンに配る。
retire_unmanaged_fish() {
    local fishdir="$HOME/.config/fish" tracked f
    # fisher は入れたファイルを _fisher_<plugin>_files に ~ 始まりのパスで記録している。
    # fisher をまだ使っていないマシンでは該当する変数が無く fish が 1 を返すので、失敗扱いにしない
    # shellcheck disable=SC2016
    tracked=$(fish -c 'for v in (set --names | string match -r "^_fisher_.*_files\$"); printf "%s\n" $$v; end' 2>/dev/null |
        sed "s|^~|$HOME|" || true)
    for f in "$fishdir"/functions/* "$fishdir"/conf.d/* "$fishdir"/completions/*; do
        [ -e "$f" ] || [ -L "$f" ] || continue
        case $(readlink "$f" 2>/dev/null || true) in "$DOTFILES_DIR/home/"*) continue ;; esac
        if printf '%s\n' "$tracked" | grep -qxF "$f"; then continue; fi
        backup "$f"
    done
}

# 以前の設定 (chezmoi 時代など) が fish_user_paths を universal 変数 (fish_variables に保存され、
# 全セッションに効く) で持っていると、古いディレクトリが PATH に残り続ける。共有サーバーでは
# 3 月に試した mise の shims が残り、~/.local/bin に無いコマンドが "No version is set for shim" で
# 失敗した。この dotfiles は PATH を conf.d/00-dotfiles.fish で毎回組み立て、universal 変数は使わない
# ので、中身を退避してから消す。要るディレクトリがあれば 00-dotfiles.fish に足す。
retire_fish_user_paths() {
    local vars="$HOME/.config/fish/fish_variables" saved
    # fish -c で読むと conf.d が global で足した値が混ざるので、保存ファイルから直接読む。
    # 値は \xHH でエスケープされ、要素の区切りは \x1e
    saved=$(sed -n 's/^SETUVAR fish_user_paths://p' "$vars" 2>/dev/null || true)
    [ -n "$saved" ] || return 0
    mkdir -p "$BACKUP_DIR"
    { printf '%b' "$saved" | tr '\036' '\n'; echo; } >"$BACKUP_DIR/fish_user_paths.txt"
    fish -c 'set -e -U fish_user_paths'
    warn "fish の universal 変数 fish_user_paths を消した (中身は ${BACKUP_DIR/#"$HOME"/\~}/fish_user_paths.txt)"
}

post_fish_plugins() {
    if ! has fish; then
        warn "fish が無いので fish プラグインを飛ばした"
        return
    fi
    log "fish プラグイン (fisher update ← ~/.config/fish/fish_plugins)"
    retire_unmanaged_fish
    retire_fish_user_paths
    local plugins="$HOME/.config/fish/fish_plugins" want
    want=$(cat "$plugins")
    # shellcheck disable=SC2016
    fish -c '
        if not functions -q fisher
            curl -fsSL https://raw.githubusercontent.com/jorgebucaran/fisher/main/functions/fisher.fish | source
        end
        fisher update
    ' || warn "fisher update が失敗した"

    # fisher は、別の方法で入れた同名ファイル (chezmoi などで置いた古いプラグイン) と衝突した
    # プラグインを入れずに、fish_plugins から消して書き戻す。fish_plugins はリポジトリへの
    # symlink なので、そのマシンの事情でリポジトリの一覧が削られてしまう。元の一覧に戻して知らせる
    if [ "$(cat "$plugins")" != "$want" ]; then
        local missing
        missing=$(comm -23 <(printf '%s\n' "$want" | sort) <(sort "$plugins") | tr '\n' ' ')
        printf '%s\n' "$want" >"$plugins"
        if [ -n "$missing" ]; then
            warn "入らなかった fish プラグイン: ${missing}"
            warn "上の fisher のエラーに出ている衝突ファイルを消して ./install.sh post"
        fi
    fi
}

# `gwq completion fish` の出力を置いておき、対話 fish が source する (config.fish)。
# 統合部分は ~/.config/gwq/config.toml の cd.launch_shell = false を見て出るので、
# link の後に作る必要がある。
post_gwq() {
    has gwq || { warn "gwq が無いので fish 統合を飛ばした"; return; }
    local out="$HOME/.local/share/dotfiles/gwq.fish"
    mkdir -p "$(dirname "$out")"
    gwq completion fish >"$out.tmp" && mv "$out.tmp" "$out"
    ok "$out"
}

# ~/.config/nvim は LazyVim starter を初期値にして、以降は手元で育てる (リポジトリ管理外)。
# init.lua の有無で判断するのは、link が lua/plugins/ の 1 ファイルだけを先に置くため。
post_lazyvim() {
    local nvim="$HOME/.config/nvim" tmp
    [ -e "$nvim/init.lua" ] && return
    has git || { warn "git が無いので LazyVim starter を飛ばした"; return; }
    log "LazyVim starter を ~/.config/nvim に取得する"
    tmp=$(mktemp -d)
    if git clone --quiet --depth 1 https://github.com/LazyVim/starter "$tmp/starter"; then
        rm -rf "$tmp/starter/.git"
        mkdir -p "$nvim"
        cp -R "$tmp/starter/." "$nvim/"
        ok "$nvim"
    else
        warn "LazyVim starter の取得に失敗した (ネットワーク?)。後で ./install.sh post"
    fi
    rm -rf "$tmp"
}

post_codex() {
    local out="$HOME/.codex/AGENTS.md"
    mkdir -p "$(dirname "$out")"
    "$DOTFILES_DIR/scripts/codex-agents.sh" >"$out.tmp"
    mv -f "$out.tmp" "$out"
    ok "$out"
}

step_post() {
    post_fish_plugins
    post_gwq
    post_lazyvim
    post_codex
}

# ─── check ───────────────────────────────────────────────────

show() {
    local label=$1 cmd=$2 note=${3:-}
    if has "$cmd"; then ok "$label"; else err "$label${note:+  … $note}"; fi
}

step_check() {
    log "root が要るもの (足りなければ ./install.sh system)"
    show "git" git
    show "curl" curl
    show "cc / make (ネイティブ拡張のビルド)" cc
    show "python3 (hiraku)" python3
    show "perl (scripts/codex-agents.sh)" perl
    show "soffice (pptx の確認)" soffice "任意: ./install.sh system"
    show "platex (日本語 LaTeX)" platex "任意: ./install.sh system か scripts/texlive.sh"

    log "CLI ツール (mise)"
    local c
    for c in mise fish nvim herdr claude codex agy gh ghq gwq rg fd fzf direnv op pandoc; do
        show "$c" "$c"
    done
    show "node (LSP・npm のツール)" node "入らなかったなら libatomic1 が無い可能性 (./install.sh system)"

    log "設定ファイル (symlink)"
    local src dst rc="$HOME/.bashrc" missing=0
    while IFS= read -r -d '' src; do
        dst="$HOME/${src#"$DOTFILES_DIR/home/"}"
        if [ "$(readlink "$dst" 2>/dev/null)" != "$src" ]; then
            err "張られていない: $dst"
            missing=$((missing + 1))
        fi
    done < <(home_files)
    [ "$missing" -eq 0 ] && ok "すべて ${DOTFILES_DIR}/home を指している"

    if grep -qF .config/dotfiles/bashrc "$rc" 2>/dev/null; then
        ok "$rc"
    else
        err "$rc から読まれていない (./install.sh link)"
    fi
}

# ─── main ────────────────────────────────────────────────────

usage() { sed -n '3,/^# ─/{/^# ─/d;s/^# \{0,1\}//;p;}' "$0"; }

declare -A TITLE=(
    [system]="システムパッケージ (apt。sudo が要る)"
    [link]="設定ファイル (home/ を ~/ に symlink・~/.bashrc・git の個人情報)"
    [tools]="CLI ツール (mise)"
    [post]="fish プラグイン・LazyVim・Codex の指示"
    [check]="確認"
)

force=0 yes=0
steps=()
for arg in "$@"; do
    case $arg in
        -f|--force) force=1 ;;
        -y|--yes) yes=1 ;;
        -h|--help) usage; exit 0 ;;
        system|link|tools|post|check) steps+=("$arg") ;;
        *) usage >&2; die "知らない引数: $arg" ;;
    esac
done
[ "$yes" = 0 ] && [ -t 0 ] && [ -t 1 ] && interactive=1
[ ${#steps[@]} -gt 0 ] || wizard=1

# worktree から link を実行すると、symlink と DOTFILES_DIR の先が worktree になり、
# worktree を消した瞬間に全部切れる。本体のチェックアウトから実行させる。
if [ "$force" = 0 ] && has git && { [ "$wizard" = 1 ] || printf '%s\n' "${steps[@]}" | grep -qx link; }; then
    git_dir=$(git -C "$DOTFILES_DIR" rev-parse --absolute-git-dir 2>/dev/null || true)
    common_dir=$(cd "$DOTFILES_DIR" && cd "$(git rev-parse --git-common-dir 2>/dev/null || echo .)" && pwd)
    if [ -n "$git_dir" ] && [ "$git_dir" != "$common_dir" ]; then
        die "worktree ($DOTFILES_DIR) から実行している。本体のチェックアウトで実行する (試すだけなら --force)"
    fi
fi

if [ "$wizard" = 0 ]; then
    for step in "${steps[@]}"; do
        log "$step: ${TITLE[$step]}"
        "step_$step"
    done
    exit 0
fi

# 対話式の通し。system は root が要るので、対話でないとき (Docker のビルドなど) は飛ばす
stages=(link tools post)
[ "$interactive" = 1 ] && stages=(system "${stages[@]}")
n=0
for step in "${stages[@]}"; do
    n=$((n + 1))
    log "$n/${#stages[@]} ${TITLE[$step]}"
    # system は入れるかどうかを中で聞く (足りないものを見せてから聞くため)
    if [ "$step" = system ] || confirm "実行する?" Y; then
        "step_$step"
    else
        warn "飛ばした (後で ./install.sh $step)"
    fi
done
log "${TITLE[check]}"
step_check
echo
ok "完了。新しいシェルを開くか \`exec bash\` で fish に切り替わる"
