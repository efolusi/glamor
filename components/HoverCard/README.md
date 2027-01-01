# HoverCard

**Scope:** general, for any app.

A **Card** that is one button: `cardHover` and `shadow-hover` under the pointer, `pressed` while the mouse is down, 16 inside. macOS. In Swift: `HoverCard(action: open) { content }`.

**Provide:** the action and the content. The content fills the card's width and is not itself pressable.

- Use it only when the whole card opens one thing. A card with its own buttons is a plain `.card(padding: G.Space.s16)`.
- Under the pointer nothing moves or grows; the fill and the shadow change at once.
- For a card of your own with another look, put `PressedReader { isPressed in … }` in the label of a button with `.plainFocusButton()`: it tells the label when the button is pressed, and the label draws the fill.
- **VoiceOver** reads the card as one button named by its content.
