# Cover

**Scope:** komando only. This card draws one screen or kind of data of komando, the first app built on Glamor. Another app may copy the pattern, not the words.

The 960 by 288 cover image: the product name and a one-line tag at the bottom left, and on the right an arrangement of flat blocks in the design system's own colours (`accent`, `warn`, `text3`, `ok` on a `border` track). It has no Swift view; `preview.html` is the source, exported as an image. Not in the Swift package yet: an app draws it with its own view, from Glamor's parts and `G` tokens.

**Provide:** the name and the tag line.

- The name is 100 at weight 600; the tag is 14 in `text2`. Both sit `space-32` from the left and bottom edges.
- The blocks use flat fills only, with `radius-12` corners, and bleed off the top and right edges.
- Don't add a gradient, a photo or a second colour accent, and don't move the words over the blocks.
