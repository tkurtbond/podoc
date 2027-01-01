---
xref-styles:
  short: '§{number}'
  where: '{kind} {number} (p. {page})'
---

Before, [here]{#here}: [here]{.xref}.

::: {#wrap .section}
# One {#one}

Text [para]{.xref}, [deep]{.xref-short}, [deep]{.xref-where}, [deep]{.xref-page}.
:::

::: box
## Inside {#inside}

### Deep [one]{.xref} {#deep}

:::: {#para}
A paragraph.
::::
:::

## Loose {#loose .unnumbered}

### Under loose {#under}

> # Quoted {#quoted}

- # Listed {#listed}

## Given {#given number=7b}

# Last {#last}

[wrap]{.xref}; [inside]{.xref}; [deep]{.xref}; [loose]{.xref}; [under]{.xref};
[quoted]{.xref}; [listed]{.xref}; [given]{.xref}; [last]{.xref}; [Last]{.xref-number}.
