# Use uplatex and dvipdfmx for Japanese LaTeX
# (platex cannot handle characters outside JIS X 0208, such as 髙 and 﨑)
$latex = 'uplatex %O %S';
$dvipdf = 'dvipdfmx %O -o %D %S';
$pdf_mode = 5;  # Use uplatex + dvipdfmx
$pdflatex = 'internal';  # Disable pdflatex
$xelatex = 'internal';  # Disable xelatex
$lualatex = 'internal';  # Disable lualatex
$postscript_mode = 0;
$dvi_mode = 0;

