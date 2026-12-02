# LUMA store asset package

Built from the existing book and cross launcher mark, the `luma_dev` design references, Instrument Sans and actual Android captures. The alternate L mark from `luma_dev` is provided only as a review candidate.

## Contents

- `branding/source`: approved mark raster, editable vector trace, wordmark layout and alternate L mark
- `branding/logos`, `branding/icons`, `branding/splash`: logo, icon and splash exports
- `google_play`: upload-sized icon, feature graphic and eight promotional phone screenshots
- `raw_screenshots/android`: selected unmodified Android app captures, except `01-today-sanitized.png`
- `apple_app_store`: opaque 1024 px icon and editable device-specific SVG layout templates
- `editable_templates`: editable Google Play SVG layouts; adjust referenced image paths as needed
- `store_listing`: store text draft
- `screenshots-contact-sheet.jpg` and `logo-icon-preview.jpg`: visual review sheets

The original Today capture contains a personal name and QA labels. It is intentionally excluded from this package. The sanitized copy uses the fictional demo name **Jordan** and neutral study text. The underlying layout is from the real app.

## Rebuild

From the repository root, install `Pillow` and `vtracer`, then run `python store_assets/build_assets.py`. The script reads the eight QA captures under `artifacts/`. The bundled exports remain usable without rebuilding.

## iOS and iPad

No iOS simulator capture was available in this Windows workspace. The SVG files in the Apple device folders are **templates only** and must not be uploaded as screenshots. Replace their placeholder with real captures from the final iOS/iPad build and review every composition. The project targets iPhone and iPad, so iPad screenshots will be needed if that support remains enabled.

## Upload status

Google Play icon, feature graphic and eight Android promotional screenshots are prepared for review. The Apple icon meets the 1024 px opaque square requirement. Final store upload remains subject to client approval, content review and store-console verification. See `ASSET_VALIDATION_REPORT.md` for the exact outstanding checks.
