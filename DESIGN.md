# ColorInvo · 條色盤

**讓手機載具，成為桌布的一部分。** Make the barcode feel at home on the wallpaper.

條色盤 plays on 條碼 and 調色盤. People come here to make an everyday tool feel personal and still get through checkout quickly. Aim for the feeling of choosing paper and ink at a stationery shop. Keep the workspace quiet enough to see the difference between two colors.

## Design decisions

1. **Lead with the widget.** Show the result at its real proportions. Use the widget renderer in both editors. Keep the wallpaper sharp and full strength. For a portrait image, approximate the top row. A plain backdrop must be one action away without deleting the image.
2. **Give color to the user.** Use neutral paper, dark ink and restrained separators. In dark mode reverse the contrast. Reserve expressive color for the user's wallpaper, ink, paper, original icon and art. Outline selected palettes and underline source tabs. For style rows use a neutral background and a heavier label, without tinting the thumbnail. Expose selection to assistive technology. Avoid a second checkmark or a colored wash that distorts the sample.
3. **Show the outcome.** Let people choose by looking at actual combinations. The barcode lines form the artwork. Treat the cat, paint and future motifs as examples of that idea. The product pitch should still work when the featured pattern changes. Keep each design consistent across previews, store assets and the site, including the inset bars in Minimal. Use the original five-stripe app icon with its white space. Never redraw it in UI code.
4. **Make experiments safe.** Preview edits immediately. Apply is the only action that writes a widget configuration. Revert restores the last applied configuration. Switching tools and dismissing the keyboard preserve work. Keep a local draft across relaunches. Saving, renaming or deleting a palette manages the collection independently. Never claim the OS has refreshed a widget based on a local write.
5. **Keep controls still.** Code, Style and Colors are the main tools. On iOS, Picks and Wallpaper offer complete palettes. Custom always opens with the current colors, followed by saved palettes. Keep color controls in that tab’s scroll view, with warnings below the pickers. Use the same glass or material surface for navigation and palette actions. For unsaved custom colors, put Save on its own row above the full-width navigation. Keep the tabs and preview fixed when Save appears or disappears. An explicit tap on a saved card replaces navigation with Close, Rename and Delete in the same bottom space. Closing keeps the preview. A matching color alone never opens management controls. Avoid shortcuts that duplicate a visible palette or navigation tab. Hide navigation during entry and preserve preview geometry where space permits. Make the focused field and dismissal reachable first. Use scrolling when large text or a short window requires it.
6. **Let the artwork be playful.** No decorative motion, bouncing icons, moving labels or automatic carousels. Use platform feedback. Keep space for selection before and after a tap.
7. **Write for the decision at hand.** Start with natural Traditional Chinese. Use short verbs and localize intent in English. Keep help optional. Show errors and recovery next to the affected input. Remove text that repeats a visible result.
8. **Protect access and scanning.** Pair foreground and background in every state including disabled. Aim for 4.5 to 1 for normal text and 3 to 1 for large text and control boundaries. Use 44 pt iOS and 48 dp Android targets. Respect text scaling, screen readers, keyboard focus and reduced motion. Prefer distinct wallpaper hues for paper, with tonal variations for monochrome images. Derive paint from the displayed paper and ink. Maintain barcode geometry, quiet zones and contrast validation. Software decoding alone cannot guarantee checkout performance.

## Before shipping

- Walk through first use, a partial paste, invalid input, a valid code, keyboard dismissal, Apply, Revert, backgrounding and relaunch. Verify a draft never replaces the active widget.
- Compare each style with the number on and off. Check every palette source, an empty library, import failure, low contrast, a long name, rename and deletion. Verify selection by shape and assistive labels.
- Inspect light and dark appearances where supported, narrow widths and large text. Check enabled, pressed, disabled and keyboard focus states. Compare preview bounds before and after input.
- On the site, test both languages, mobile and desktop, keyboard operation, the store link and support pages. Show a working example before explaining setup. Use only sample codes.
- Record which checks ran and any gaps. When changing a design decision, update this guide and its regression coverage together.

See [brand ownership](BRAND.md), [store screenshot review](design-qa.md), [Apple motion guidance](https://developer.apple.com/design/human-interface-guidelines/motion) and [user control and freedom](https://www.nngroup.com/articles/user-control-and-freedom/).
