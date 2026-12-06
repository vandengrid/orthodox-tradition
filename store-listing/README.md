# Store listing texts

One folder per store locale (`en-US`, `ru-RU`), one plain-text file per listing field. The same
texts serve every store; each field notes the strictest limit that applies to it.

| File | Google Play | App Store (iOS, macOS) | Microsoft Store | Limit |
|---|---|---|---|---|
| `title.txt` | App name | Name | Product name (reserved) | 30 |
| `subtitle.txt` | — | Subtitle | — | 30 |
| `short-description.txt` | Short description | — | Short description | 80 |
| `promotional-text.txt` | — | Promotional text (editable without review) | — | 170 |
| `description.txt` | Full description | Description | Description | 4000 |
| `keywords.txt` | — | Keywords (comma-separated, no spaces) | Search terms (pick up to 7) | 100 |

What's new per version lives in [`../release-notes/<X.Y.Z>/`](../release-notes/README.md)
(`en-US.txt`, `ru-RU.txt`). Screenshots live in
[`../store-screenshots/<platform>/<lang>/`](../store-screenshots/), produced by
[`../tool/store/make_store_screenshots.ps1`](../tool/store/make_store_screenshots.ps1).

Plain text, no Markdown. Keep claims true to the shipped app: fully offline, no ads, no accounts,
no data collected.
