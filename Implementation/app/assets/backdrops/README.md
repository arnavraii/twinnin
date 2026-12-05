# Backdrop slots — one per game

Drop a backdrop image here and rebuild. The file name decides which game it
belongs to, and nothing else has to change:

| Game | File |
|---|---|
| Chemistry Cards | `chemistry_cards.png` |
| Would You Rather | `would_you_rather.png` |
| Who Is More Likely | `who_is_more_likely.png` |
| Guess Me | `guess_me.png` |
| Red / Green Flag | `red_green_flag.png` |

Until a file is here, that game's stage shows a plainly marked empty slot
naming this path, so an absent backdrop reads as *not supplied yet* rather than
as a design decision.

**One image per game, never one shared image.** Composition is each renderer's
identity, and a single backdrop behind all five would erase the distinction the
four-axis test reads (rule 4, rule 79, M2 §2.6).

The image is drawn full-bleed and cropped to fill (`BoxFit.cover`), beneath the
stage's light pool and vignette. Where a game supplies art, that renderer's own
painted *scenery* steps aside so the image is not hidden behind it; the game's
*geometry* — an axis, a seam, a fulcrum, the light — is painted either way,
because a backdrop must never be able to take the gesture's reference away with
it.

Nothing here is a product decision about what the art should be. These are
slots.
