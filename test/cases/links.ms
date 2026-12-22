.LP
A \c
.pdfhref W -D "http://example.com" -A "\c" \
 -- "link"
\& and \c
.pdfhref W -D "http://example.com/ref" -A "\c" \
 -- "ref"
\& and \c
.pdfhref W -D "http://example.com/ref" -A "\c" \
 -- "r1"
\& and \c
.pdfhref W -D "http://example.com/ref" -A "\c" \
 -- "r1"
\&.
An image
[IMAGE: alt text] \" "img.png" "0p"
inline, an autolink \c
.pdfhref W -D "http://a.b/c" -A "\c" \
 -- "http://a.b/c"
\& and \c
.pdfhref W -D "mailto:me%40example.com" -A "\c" \
 -- "me\(atexample.com"
\&, and a span.
\" .IMAGE "fig.png"
.ce 2
.pdfhref M "fig:one"
A figure caption
.sp 1
.LP
Text with a note\**
.FS
The note\(cqs text,
.PP
with a second paragraph.
.FE
and an inline note\**
.FS
Inline \f[I]note\f[R].
.FE
and the same note again.\**
.FS
The note\(cqs text,
.PP
with a second paragraph.
.FE
