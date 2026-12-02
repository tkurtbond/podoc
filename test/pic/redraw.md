# Pictures drawn every time

A block whose image is there already uses it:

```pic
box "reused"
```

Blocks that may read a file are drawn every time (decision 77): a `.PS
<file` line,

```pic
.PS <fig.pic
```

pic's `copy "file"`,

```pic
copy "part.pic"
```

a line that starts with `.so`,

```pic
.so part.pic
box "so"
```

and, by mistake, the word copy in a string:

```pic
box "a copy"
```
