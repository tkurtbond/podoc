---
pic:
  format: png
  diagrams:
    lower:
      dpi: 96
---

# PNG

The map `pic` makes every picture a PNG, at 192 dots per inch; its
width is 410 pixels (the stand-in's), so 205 px:

```pic
box "map"
```

`pic.diagrams.lower.dpi`, 96 dots per inch, so 410 px:

```{.pic #lower}
box "lower"
```

The block's own width or height is kept, and none added:

```{.pic width=50%}
box "width"
```

```{.pic height=1in}
box "height"
```

A bad format, and the next place, the map's, is taken:

```{.pic format=jpeg}
box "jpeg"
```

Bad resolutions, and the default is taken:

```{.pic dpi=0}
box "zero"
```

```{.pic dpi=2401}
box "too many"
```

```{.pic dpi=96x}
box "not a number"
```

SVG, given on the block: `dpi` means nothing, and is not looked at:

```{.pic format=svg dpi=nonsense}
box "svg"
```
