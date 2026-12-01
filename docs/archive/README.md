# archive — 使わなくなったツールの資料

現在の構成では使っていないツールについての資料の置き場です。
設計から外した経緯ごと残しておき、再検討するときだけ読み返します。
**ここにあるツールの再導入は提案しない** (→ リポジトリ直下の [CLAUDE.md](../../CLAUDE.md))。

| ファイル | 対象 | 退避した理由 |
| --- | --- | --- |
| [ref-tips-zsh-zeno.md](./ref-tips-zsh-zeno.md) | zsh / zeno | シェルは fish に統一していて zsh は使っていない。fish に移植する発想だけが価値だったが、fish 側の候補は [shell/ref-tips.md](../shell/ref-tips.md) で足りている |
| [ref-tips-ghostty.md](./ref-tips-ghostty.md) | Ghostty | ターミナルは WezTerm + herdr で確定していて、Ghostty への移行予定がない |
| [nix/](./nix/) | Nix / Home Manager | root の無い共有サーバーで使えず、Docker では nix-daemon の世話が要ったため、mise + symlink に置き換えた ([plans/nixless-mise-symlink-redesign.md](../../plans/nixless-mise-symlink-redesign.md))。中の資料は Nix 時代の構成を前提に書かれている |
