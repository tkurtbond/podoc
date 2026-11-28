---
pic:
  diagrams:
    fromid:
      text: tex
  text: troff
---

The attribute, `text=tex`:

```{.pic text=tex}
box "$x$"
```

From `pic.diagrams.fromid`:

```{.pic #fromid}
box "$y$"
```

A bad attribute is warned of; the next place is the map `pic`:

```{.pic text=bogus}
box "z"
```

A graphic with a name, placed where it is:

```pic
figname = flow
box "in"; arrow; box "out"
```

A warning from mppic:

```pic
box "WARN"
```

An error: the block stays a code block.

```pic
box "BAD"
```
