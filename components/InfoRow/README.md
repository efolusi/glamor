# InfoRow

**Scope:** general, for any app.

A label on the left in `text2` and its value on the right in `text`, 40 high and 16 in from the sides. macOS. In Swift: `InfoRow("Port", "5432")`, or `InfoRow(label: "State") { Pill(text: "Up", color: G.ok) }` for a value that is a view.

**Provide:** a short label and the value.

- Stack them in a `CardList`, which draws the hairlines.
- The value can be selected and copied. A long one wraps, aligned right, and the row grows.
- In a detail panel beside a list, use `DetailField`, whose label column has a fixed width.
