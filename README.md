# podoc

This software is developed with the aid of AI.

A proof of concept: the parts of [pandoc](https://pandoc.org) that a
set of writing builds need, as one Oberon-2 program built with the
Peaseblossom Oberon Compiler (`poc`). It reads pandoc markdown
with YAML metadata, reStructuredText and Org mode, writes HTML, groff
`ms`, ConTeXt, markdown and plain text, and the `mm` and `mom` macros and Lout,
which pandoc does not, and makes PDFs with poroff, `groff`,
`pdfroff`, `context`, `pdfmom` or polout, on systems too small or too unusual
for pandoc.

How to build, install and use it is in
[docs/user/podoc.md](docs/user/podoc.md); known differences from
pandoc are in [docs/user/differences.md](docs/user/differences.md).
The scope and the reasons for it are in
[docs/research/podoc-scope.md](docs/research/podoc-scope.md), and the
plan, phase by phase, in [PLAN.md](PLAN.md). What each release
brought is in [NEWS.md](NEWS.md).

## Building

It needs `poc` and the poc libraries ArgParser, Ropes and pounicode,
installed under both size models in `~/.local/lib/poc` (`POCLIBDIR`),
and GNU make. It builds and passes its tests on Linux, FreeBSD,
NetBSD and OpenBSD.

podoc uses these repositories:

| Repository | Version | What it is | Install |
|---|---|---|---|
| [peaseblossom](https://github.com/tkurtbond/peaseblossom) | 0.23.0 | `poc`, the Peaseblossom Oberon-2 compiler | see its `doc/users-guide.md` |
| [oberon-argparser](https://github.com/tkurtbond/oberon-argparser) | 0.2.0 | ArgParser: the command line | `make -f pocGNUmakefile install` |
| [pounicode](https://github.com/tkurtbond/pounicode) | 0.1.0 | `Utf8`, `Unicode`, `Utf8Strings`, `Utf8Files` | `make install` |
| [oberon-ropes](https://github.com/tkurtbond/oberon-ropes) | 0.1.0 | Ropes: the text of the AST and the output; RopeTables: its tables; RopesUtf8: case mapping as pandoc's | `make -f pocGNUmakefile install`, after pounicode |

Each library installs itself under both size models in
`~/.local/lib/poc`. Install pounicode before oberon-ropes, whose
second library, `ropesutf8`, is built against it. podoc needs these
versions of the libraries or later, and is tested with that `poc`. A
library records the `poc` that built it, so rebuild and reinstall the
libraries after upgrading `poc`.

PDF through ms and mm (the default) needs
[poroff](https://github.com/tkurtbond/poroff) 0.1.0 or later, or, with
`--pdf-engine=groff`, groff.

PDF through Lout (`-t lout`, `--pdf-engine=polout`) and equations
(`-F polout-eq`) need [polout](https://github.com/tkurtbond/polout)
0.4.0 or later: 0.3.0 stops on an `@HSpan` or `@VSpan` out of place.
podoc is tested with 0.5.0.

    make            # build/O2/podoc and build/OC/podoc
    make test       # the unit and case tests, under both
    make install    # podoc and subs2yaml in ~/.local/bin (PREFIX)
    make clean

## Using

The command line is pandoc's:

    podoc [OPTIONS] [FILES]

podoc reads pandoc markdown with YAML metadata, `rst` or `org` (`-f`).
It writes `html`, `ms`, `mm`, `mom`, `context`, `lout`, `markdown`, `plain`
or `json` (chosen by `-t`, or by `-o`'s extension as pandoc infers
it), standalone with `-s` and pandoc's templates. It makes PDF with
poroff (the default for ms and mm), `groff`, `pdfroff`, `pdfmom`,
`context` or polout, and it runs
built-in code for `pandoc-include` and the Lua filters the writing
builds use.
`podoc --help` lists the options.

## Releases

Each release on GitHub has the source, `podoc-x.y.z.tar.gz`, its
SHA-256 sum in `SHA256SUMS`, and `SHA256SUMS.asc`, that file signed
with gpg by T. Kurt Bond's key,
`2A83 B710 14EF CA1C 8F30  FB40 E4C8 24CF 66BC 045C`. To check a
download:

    gpg --verify SHA256SUMS.asc SHA256SUMS
    sha256sum -c SHA256SUMS                   # Linux, FreeBSD
    cksum -a sha256 -c SHA256SUMS             # NetBSD (silent if it matches)
    sha256 -C SHA256SUMS podoc-x.y.z.tar.gz   # OpenBSD

The release's tag, `vx.y.z`, is signed with the same key
(`git tag -v vx.y.z`).

## License

BSD 3-Clause; see [LICENSE](LICENSE). The default templates are
pandoc's, used under their BSD 3-Clause licence, except mm's, mom's and
Lout's, which are podoc's own; see
[data/templates/README](data/templates/README).
