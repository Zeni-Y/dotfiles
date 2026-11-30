# ─────────────────────────────────────────────────────────────
# Codex CLI: OpenAI 公式のコーディングエージェント
#
# パッケージは nixpkgs の `pkgs.codex` (Rust 実装)。オーバーレイは要らない。
# 設定の配布は home-manager 標準の `programs.codex` モジュールに任せる。
#
# 全体指示 (AGENTS.md) を「連結して」配っているのは、codex が起動時に読む
# user スコープの指示が CODEX_HOME/AGENTS.md の 1 枚だけで、Claude Code の
# rules/ のようなトピック分割 (frontmatter の paths: によるスコープ) を
# 持たないため。同じ内容を 2 箇所に書くと片方が古くなるので、配布元は
# home/claude-code/ のままにして、ここでは読んで繋ぐだけにする。
# rules/nix.md を含めないのは、あれが「.nix を読んだときだけ載る」前提で
# 書かれたルールで、常時載る AGENTS.md には重いため。
#
# ほかのツールが user スコープの指示を足せるよう、~/.codex/AGENTS.md は
# Nix store への symlink ではなく、activation で組み立てる実ファイルにしている。
# codex は user スコープで 1 枚しか読まない (AGENTS.override.md は AGENTS.md を
# 置き換えるだけで足し合わせない) ので、ほかのツールの指示も同じ 1 枚に入れるしかない。
# 置き場所の取り決めは docs/codex/codex.md 7 章。
#
# home/cli/ ではなくトップレベルに置いているのは home/claude-code/ と同じ理由。
# シェル統合を持つ CLI ではなく、指示ファイルを配るモジュールだから。
# ─────────────────────────────────────────────────────────────
{ lib, pkgs, ... }:

let
  # HTML コメントを落として読む。Claude Code はコンテキストに載せる前に
  # 自分で除去するのでコメントに人間向けの注記を書いてあるが、codex は
  # 除去しないのでそのまま指示として読まれてしまう (「Claude のコンテキストには
  # 載らない」と書いてあるコメントが載る、という状態になる)。
  readWithoutComments =
    path:
    let
      parts = builtins.split "<!--([^-]|-[^-]|--[^>])*-->" (builtins.readFile path);
    in
    lib.concatStrings (builtins.filter builtins.isString parts);

  # ブランチの接頭辞だけはエージェントごとに分ける。どちらが切ったブランチか
  # `git branch` で判別できるようにするため。共通ルール側は `claude/<topic>` の
  # ままにして、ここで読み替える (この 1 箇所で済むよう、元ファイルでは
  # 接頭辞を必ず `claude/<topic>` という同じ表記で書く)。
  toCodexBranch = lib.replaceStrings [ "claude/<topic>" ] [ "codex/<topic>" ];

  # 連結した結果を読むのは codex なので、元ファイル中の
  # 「詳細は ~/.claude/rules/... にある」という参照が宙に浮く。
  # それが下に繋がっていることだけ先に伝えておく。
  preamble = ''
    # 全体指示 (Codex)

    このファイルは dotfiles-nix の `home/codex.nix` が生成している。直接編集しない
    (次の `home-manager switch` で作り直される)。ほかのツールが足す指示は
    `AGENTS.d/*.md` に置き、`${assembleName}` を実行すると末尾に連結される。

    内容は Claude Code と共通の個人設定。読むときの前提だけ先に書く。

    - 文中で `~/.claude/rules/*.md` を参照している箇所は、その内容をこのファイルの
      後半に連結してある。
    - **ブランチは `codex/<topic>`** (Claude Code は `claude/<topic>`)。以下の記述は
      Codex 向けに置換済み。
    - `claude --worktree <name>` は Claude Code 専用の機能なので使わない。worktree は
      `gwq add -b codex/<topic>` か `git worktree add` で作る。
  '';

  sharedInstructions = [
    ./claude-code/CLAUDE.md
    ./claude-code/rules/git-workflow.md
    ./claude-code/rules/git-worktree.md
  ];

  agentsMd = lib.concatStringsSep "\n" (
    [ preamble ] ++ map (path: toCodexBranch (readWithoutComments path)) sharedInstructions
  );

  # 組み立てスクリプトが「自分が生成したファイルか」を見分ける目印。
  # preamble の 1 行目と同じ文字列にしておく。
  generatedMarker = "# 全体指示 (Codex)";

  assembleName = "codex-agents-assemble";

  # ~/.codex/AGENTS.md = この .nix が作る共通部分 + AGENTS.d/*.md (名前順)。
  # activation から毎回呼ぶほか、ほかのツールが AGENTS.d/ を書き換えたあと
  # switch を待たずに反映できるよう PATH にも入れる。
  assemble = pkgs.writeShellApplication {
    name = assembleName;
    runtimeInputs = [
      pkgs.coreutils
      pkgs.findutils
    ];
    text = ''
      codex_home="''${CODEX_HOME:-$HOME/.codex}"
      target="$codex_home/AGENTS.md"
      dropin_dir="$codex_home/AGENTS.d"
      # codex が読む指示 (user + project の合計) の既定の上限 (project_doc_max_bytes)。
      limit=32768

      mkdir -p "$codex_home"

      # 手で置かれた実ファイル (この仕組みより前のもの) を黙って消さない。
      if [ -f "$target" ] && [ ! -L "$target" ] \
        && [ "$(head -n 1 "$target")" != ${lib.escapeShellArg generatedMarker} ]; then
        mv "$target" "$target.bak"
        echo "${assembleName}: 既存の $target を $target.bak に退避しました" >&2
      fi

      tmp="$(mktemp "$codex_home/.AGENTS.md.XXXXXX")"
      trap 'rm -f "$tmp"' EXIT
      cat ${pkgs.writeText "codex-agents-base.md" agentsMd} > "$tmp"
      if [ -d "$dropin_dir" ]; then
        # 連結順をロケールに依存させない。
        while IFS= read -r -d "" f; do
          printf '\n' >> "$tmp"
          cat "$f" >> "$tmp"
        done < <(find "$dropin_dir" -maxdepth 1 -name '*.md' \( -type f -o -type l \) -print0 | LC_ALL=C sort -z)
      fi
      chmod 0644 "$tmp"
      # rename は symlink (以前の世代が置いたもの) もそのまま置き換える。
      mv -f "$tmp" "$target"
      trap - EXIT

      size="$(wc -c < "$target")"
      if [ "$size" -gt "$limit" ]; then
        echo "${assembleName}: $target が $size バイトあり、codex が読む上限 ($limit) を超えています。超えた分は読まれません" >&2
      fi
    '';
  };
in
{
  # 置換漏れを評価時に落とす。共通ルール側の `claude/<topic>` という表記が変わると
  # toCodexBranch が無言で何もしなくなり、Codex に `claude/` のまま配られてしまう。
  assertions = [
    {
      assertion = lib.hasInfix "codex/<topic>" agentsMd;
      message = ''
        home/codex.nix: ブランチ接頭辞の置換が効いていません。
        home/claude-code/ 側の `claude/<topic>` という表記を確認してください。
      '';
    }
  ];

  # → ~/.codex/AGENTS.md (実ファイル)。linkGeneration の後に置くのは、以前の世代が
  # 置いた symlink を Home Manager が片付けた後に書くため。
  home.activation.codexAgentsMd = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ${lib.getExe assemble}
  '';

  home.packages = [ assemble ];

  programs.codex = {
    enable = true;
    package = pkgs.codex;

    # context は宣言しない。宣言すると ~/.codex/AGENTS.md が Nix store への
    # symlink になり、ほかのツールの指示を足せなくなる (上の activation で作る)。

    # ── ここで宣言していないもの ──
    #
    # settings (~/.codex/config.toml): codex 自身が書き換えるファイル。
    #   TUI で選んだモデルや承認したコマンドの記憶がここに落ちるので、Nix で
    #   配ると Nix store への symlink (読み取り専用) になって書き込みが失敗する。
    #   `programs.claude-code.settings` を宣言していないのと同じ判断。
    #
    # ~/.codex/auth.json: `codex login` が書く認証情報。
    # ~/.codex/sessions/, history.jsonl: セッションログ。マシンローカルでよい。
  };
}
