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
end
