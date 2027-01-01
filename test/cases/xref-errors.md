---
xref-styles:
  bad: {number: x}
  default: 'see {number}'
---

Before any heading, [here]{#here}: [here]{.xref}; [here]{.xref-title}.

# Same {#one}

# Same {#two}

Missing: [nope]{.xref}; [own text]{.xref to=nope}; [fig:none]{.xref-page}.

Twice: [Same]{.xref}. No style: [one]{.xref-bad}.
