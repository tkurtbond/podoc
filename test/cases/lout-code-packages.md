Lout's program packages for the languages they cover, podoc's own
highlighting for the others, and for inline code: `print('a')`{.python}.

``` python
def f(x):
    return 'a'  # a comment
```

``` c
char c = '\'';  /* straight */
```

``` cpp
int main() { return 0; }
```

``` {.ruby .proportional}
puts `ls`
```

``` oberon
MODULE M; (* a comment *) END M.
```

A language Lout's packages lack:

``` pascal
program P; begin writeln('a') end.
```

``` sh
echo 'a'  # a comment
```

Text that would end the package's symbol, in podoc's own:

``` python
s = "@End @Python"
```

The plain style, and no language:

``` {.python .plain}
x = 1
```

```
plain {text}
next line
```
