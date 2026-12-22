.H 1 "A heading with \f[BI]italic\fP, \f[CB]code\fP and a link" "\*F"
.FS
Its note.
.FE
.pdfhref O 1 "\n(H1  A heading with italic, code and a link"
.pdfhref M "a-heading-with-italic-code-and-a-link"
.P
A paragraph with two notes\*F\*F,
.pdFN -1
.FS
One.
.P
Another paragraph, and code:
.pdCS
\f[CR]x := 1\f[R]
.pdCE
.FE
.pdFN +1
.FS
Two.
.pdFS
.br
\f[B]in\f[R]\0\0\f[B]a note\f[R]
.br
1\0\02
.br
.FE
a
.br
line break, H\*[pdSB]2\*[pdSY]O, x\*[pdSU]2\*[pdSX],
\X'SetColor:0.7 0.7 0.7 rgb'struck\X'SetColor:black', S\s-2MALL\s0
C\s-2APS\s0, `single' and \(lqdouble\(rq quotes, $e = mc\(ha2$ and
.pdQS
$$\(rssum x$$
.pdQE
after.
\&.A line that begins with a dot.
.H 2 "Lists"
.pdfhref O 2 "\n(H1.\n(H2  Lists"
.pdfhref M "there"
.BL "" 1
.LI
tight
.LI
list
.LB 5 0 2 2 1 0 1
.LI
parens
.LI
again
.LE
.LE
.AL 1 5
.LI
loose
.LI
list
.pdQS
quoted, with a list:
.AL a 5 1
.LI
alpha
.LI
beta
.LE
.pdQE
.LI
from seven
.LI
eight
.LE
.LB 7 0 2 3 i 0 1
.LI
roman
.LI
in parens
.LE
.AL 1 5 1
.LI
default
.LE
.BL "" 1
.LI
1
.BL "" 1
.LI
2
.BL "" 1
.LI
3
.BL "" 1
.LI
4
.BL "" 1
.LI
5
.BL "" 1
.LI
6
.pdLS
.pdLI "\(bu"
7, deeper than mm\(cqs
.pdLI "\(bu"
7 again
.pdLS
.pdLI "i." 1
8
.pdLE
.pdLE
.LE
.LE
.LE
.LE
.LE
.LI
.pdHN 1
.pdHL
\f[B]\n(H1\ \ A heading in a list\f[R]\*F
.FS
Noted.
.FE
.br
.pdfhref O 1 "\n(H1  A heading in a list"
.pdfhref M "a-heading-in-a-list"
.LI
A | line
.br
block
.LE
.pdDT
\f[B]Short\f[R]
.pdDS
beside its definition
.pdDE
.pdDT
\f[B]Two\f[R]
.pdDS
first
.br
second
.pdDE
.pdDT
\f[B]A term that is much too long to go beside it\f[R]
.pdDS
below
.pdCS
\f[CR]int x; /* code */\f[R]
.pdCE
.pdDE
.H 2 "Tables and figures"
.pdfhref O 2 "\n(H1.\n(H2  Tables and figures"
.pdfhref M "tables-and-figures"
.pdNE 6v
.TB "A \f[I]caption\f[R]\*F"
.FS
In a caption.
.FE
.na
.TS H
delim(@@) tab(	);
l r.
T{
Left
T}	T{
Right\*F
T}
_
.TH
T{
a
T}	T{
1
T}
.TE
.ad
.FS
In a table.
.FE
.na
.TS H
delim(@@) tab(	);
lw(11.7n) lw(3.9n).
T{
cell
T}	T{
b
T}
_
.TH
T{
two
.P
blocks
.pdFS
.br
\f[B]x\f[R]\0\0\f[B]y\f[R]
.br
1\0\02
.br
T}	T{
T}
.TE
.ad
.na
.TS
delim(@@) tab(	);
l l.
T{
no
T}	T{
head
T}
.TE
.ad
.pdfhref M "fig"
.pdFS
.BP "fig.eps"
.FG "A \f[I]figure\f[R]"
.P
.BP "alone.pdf"
in text
[IMAGE: alt] \" .IMAGE "pic.xyz"
.pdHR
.pdHU 1
.HU "Unnumbered"
.pdHE
.pdfhref O 1 "Unnumbered"
.pdfhref M "unnumbered"
.pdfhref M "div"
.P
A div.
.SP 2
.P
\s+2raw\s0
