# latexmk の既定を「platex → dvi → dvipdfmx → pdf」に倒す。
# latexmk の既定は pdflatex 直行なので、これが無いと jsarticle などが通らない。
# latexmk はこの後にカレントディレクトリの ./.latexmkrc を読むので、
# pdflatex や lualatex を使う文書はプロジェクト側で上書きできる。
#
# TeX Live 本体は packages/apt-tex.txt (root あり) か scripts/texlive.sh (root 無し)。

# -kanji=utf8 は入力の文字コードの明示。省略すると環境変数まかせになり、
# ロケールが C の環境 (コンテナや ssh 越し) で文字化けする。
$latex     = 'platex -kanji=utf8 -halt-on-error -interaction=nonstopmode -synctex=1 %O %S';
$bibtex    = 'pbibtex -kanji=utf8 %O %B';
$makeindex = 'mendex %O -o %D %S';
$dvipdf    = 'dvipdfmx %O -o %D %S';

# 3 = latex で dvi を作り $dvipdf で pdf にする。1 (pdflatex 直行) だと
# dvipdfmx を通らないので和文フォントの埋め込みが効かない。
$pdf_mode = 3;

# 相互参照や文献の番号が収束するまで回す回数の上限
$max_repeat = 5;
