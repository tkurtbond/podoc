# Pictures for HTML

The image keeps the block's identifier and attributes, but `text`:

```{.pic #kept width=50% text=tex}
box "kept"
```

A warning from groff; the picture is drawn:

```pic
box "WARN"
```

An error from groff:

```pic
box "BAD"
```

A picture that draws nothing:

```pic
EMPTY
```

Ghostscript fails:

```pic
box "GSFAIL"
```

pdftocairo fails:

```pic
box "CAIROFAIL"
```
