# A heading with *italic*, `code` and a [link](#there)^[Its note.]

A paragraph with two notes[^1][^2], a \
line break, H~2~O, x^2^, ~~struck~~, [Small Caps]{.smallcaps}, 'single'
and "double" quotes, $e = mc^2$ and $$\sum x$$ after.
.A line that begins with a dot.

[^1]: One.

    Another paragraph, and code:

    ```
    x := 1
    ```

[^2]: Two.

    | in | a note |
    |----|--------|
    | 1  | 2      |

## Lists {#there}

- tight
- list
    1) parens
    2) again

1. loose

2. list

    > quoted, with a list:
    >
    > a. alpha
    > b. beta

7. from seven
8. eight

(i) roman
(ii) in parens

#. default

- 1
    - 2
        - 3
            - 4
                - 5
                    - 6
                        - 7, deeper than mm's
                        - 7 again

                            i. 8

- # A heading in a list^[Noted.]

- | A | line
  | block

Short
:   beside its definition

Two
:   first

:   second

A term that is much too long to go beside it
:   below

    ```c
    int x; /* code */
    ```

## Tables and figures

| Left | Right^[In a table.] |
|:-----|------:|
| a    | 1     |

: A *caption*^[In a caption.]

+-----------+---+
| cell      | b |
+===========+===+
| two       |   |
|           |   |
| blocks    |   |
|           |   |
| | x | y | |   |
| |---|---| |   |
| | 1 | 2 | |   |
+-----------+---+

  ---- ----
  no   head
  ---- ----

![A *figure*](fig.eps){#fig width=2in}

![](alone.pdf) in text ![alt](pic.xyz)

---

# Unnumbered {-}

::: {#div}
A div.
:::

```{=mm}
.SP 2
```

`\s+2`{=mm}raw`\s0`{=mm} `.ms`{=ms}
