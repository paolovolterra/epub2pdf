#set table(stroke: 0.5pt + luma(150), inset: 5pt, fill: (x, y) => if y == 0 { luma(232) })
#show table: set text(size: 9pt)
#show table: set par(justify: false)
#show table.cell.where(y: 0): set text(weight: "bold")
#show figure.where(kind: table): set block(breakable: true)
#show raw: set text(size: 8.5pt)
#show table.cell: set align(left + top)
// pandoc 3.14 chiama #divider() ma con typst < 0.15 lo definisce come contenuto: ridefinito come funzione
#let divider() = line(start: (25%, 0%), end: (75%, 0%), stroke: 0.5pt + luma(150))
