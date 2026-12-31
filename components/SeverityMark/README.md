# SeverityMark

**Scope:** general, for any app.

How serious a finding is, by shape as well as colour: a circle in `danger` for a problem, a triangle in `warn` for a warning. iPhone and iPad. In Swift: `SeverityMark(problem: true)`.

**Provide:** whether it is a problem; `false` draws the warning.

- Put it before the finding's sentence. Both shapes take the same width, 20 at the default text size and growing with it, so every sentence starts at the same place.
- For health beside a name, use **StatusDot**.
- **VoiceOver** reads "Problem" or "Warning", in the person's language.
