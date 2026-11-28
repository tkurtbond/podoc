# Pictures

A picture without `.PS`:

```pic
box "A"; arrow; circle "B"
```

One with `.PS` and a size:

```{.pic #sized}
.PS 2
box "sized"
.PE
```

One read from a file, which holds its own `.PS` and `.PE`:

```pic
.PS <fig.pic
```

A line that only starts with `.PS` is not a `.PS` line:

```pic
.PSX
line
```

Other code is left alone:

```python
print(".PS")
```

## Right after a heading

```pic
box "after"
```

> ### In a quote
>
> ```pic
> box "quoted"
> ```
