---
title: Cross-references
xref-styles:
  short: '§{number}, p. {page}'
  named: '*{title}*'
  paren: '{kind} {number} (p. {page})'
---

# Start {#start}

Full: [rules]{.xref}.

By its text: [The *Rules* of Play]{.xref}.

Own text: [the rules]{.xref to=rules}, [the *rules*]{.xref to="#rules"}; no text: []{.xref to=rules}.

Parts: [rules]{.xref-number}, [rules]{.xref-title}, [rules]{.xref-page}.

Styles: [rules]{.xref-short}; [rules]{.xref-named}; [rules]{.xref-paren}.

A paragraph: [surprise]{.xref}; one marked by a span: [second]{.xref-short}; words: [words]{.xref-page}.

No number: [loose]{.xref}; [loose]{.xref-number}; [loose]{.xref-short}; [loose]{.xref-paren}.

A figure: [fig:map]{.xref}; a table: [tbl:odds]{.xref}; a bare one: [bare]{.xref}.

In a note.^[See [rules]{.xref}.]

- In a list: [surprise]{.xref-page}.

## The *Rules* of Play^[A note.] {#rules}

::: {#surprise}
A surprised character loses an action.
:::

[]{#second}A second paragraph, with [marked words]{#words} in it.

![A map](../images/up.png){#fig:map}

| Roll | Odds |
|---|---|
| 1 | 2 |

: The odds {#tbl:odds}

::: {#bare}
![](../images/up.png)
:::

## Loose Ends {#loose .unnumbered}

Back to [start]{.xref}.

## After [rules]{.xref-title} {#after}

See [after]{.xref}, and `xref` in code.
