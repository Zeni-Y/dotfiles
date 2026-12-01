function __herdr_session_names --description 'herdr のセッション名を補完候補として列挙する'
    # 説明欄 (タブの後ろ) に running / stopped を出す。attach したいのは
    # 大抵 running、delete できるのは stopped だけなので、選ぶときの手掛かりになる。
    herdr session list --json 2>/dev/null \
        | jq -r '.sessions[] | "\(.name)\t\(if .running then "running" else "stopped" end)"'
end
