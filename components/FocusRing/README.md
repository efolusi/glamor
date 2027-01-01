# FocusRing

**Scope:** general, for any app.

The one keyboard focus ring: 2 thick in the accent theme's focus colour, 2 outside the shape. It replaces the system's ring on the view it sits on. macOS.

Glamor's controls and button styles draw it themselves. For your own view, in Swift: `.focusRing(G.Radius.r8)` on a rounded shape, `.focusRingCapsule()` on a capsule, and `.focusRingInside()` in a list row, where a ring outside would be cut. Each puts the `FocusRing` modifier on the view.

**Provide:** the corner radius of the shape. For a control that tracks its own focus with `@FocusState`, such as a menu, pass `isFocused:` too; `.focusRing` and `.focusRingCapsule` take it.

- For a plain button that draws its own shape, use `.plainFocusButton()`: it has the ring and feeds it the button's focus.
- A `ButtonStyle` cannot read the focus of its button. When your own style draws the ring, put `.focusFed()` on the `Button`.
- The person sees the ring with Keyboard navigation on (System Settings › Keyboard).
