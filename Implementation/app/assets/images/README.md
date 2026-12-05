# Image slots

Put the app's images here and rebuild. They are bundled automatically (each folder is listed in `pubspec.yaml`).

| Folder | What goes in it | Size / format |
|---|---|---|
| `backgrounds/` | Full-screen backgrounds. First one: `welcome.jpg` for the Welcome screen. | 1440 x 3200 px portrait (20:9), JPG/WebP ~q80, under 600 KB. Subject in the middle band; bottom ~35% plain and dark (headline and buttons sit there). |
| `icons/` | Custom icons (anything not covered by the built-in icon set). | SVG preferred; otherwise PNG at 3x (e.g. 72 x 72 px for a 24 dp icon), transparent background, single colour. |
| `illustrations/` | Empty-state and explainer artwork (no matches yet, no messages, safety, etc.). | PNG/WebP with transparent background, around 1200 px on the long side. |
| `app_icon/` | The launcher icon source. | 1024 x 1024 px PNG, no transparency, plus `foreground.png` 1024 x 1024 with the mark inside the centre 66% (Android adaptive). |

Notes
- File names: lowercase, underscores, no spaces (`welcome.jpg`, `empty_matches.png`).
- Text is never baked into an image: copy must exist in English and French and stay readable.
- Text over an image always sits on a dark scrim, which the app adds (rule 26).
- Game stage backdrops have their own slots in `assets/backdrops/` (one per game, never shared).
- `app_icon/` is a working slot only: the final logo, splash and store assets stay blocked until trademark clearance (D-M2-37).
