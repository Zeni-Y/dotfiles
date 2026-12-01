function dev --description 'ghq 配下のリポジトリ / worktree に移動する'
    set -l target (ghq-path $argv)

    # fzf を Esc / ctrl+c で抜けたときは何も返らない。
    # ここで止めないと引数無しの cd が走ってホームに飛ぶ。
    # (fish の exit は関数ではなくシェル自体を終わらせるので return で抜ける)
    if test -z "$target"
        return 1
    end

    cd $target
    or return 1

    # herdr の中ならワークスペース名も移動先に合わせる。
    # herdr のラベルはワークスペース作成時のディレクトリ名で決まるため、
    # 同じワークスペースの中で cd しただけでは追従しない。
    # ラベルは "<repo>=<branch>" の形になるので、worktree に居るのか
    # 本体に居るのかがタブバーだけで分かる。
    if set -q HERDR_WORKSPACE_ID
        herdr workspace rename $HERDR_WORKSPACE_ID (path basename $target) >/dev/null
    end
end
