# LUMA asset validation report

Date: 2026-12-02 (Asia/Kolkata)

## Sources and identity

- Existing approved book and cross mark retained for launcher and store icons.
- Older `luma_dev` L mark kept separately as a review candidate.
- Colors checked against `luma_dev/tokens/tokens.json` and `lib/ui/luma_design.dart`.
- The repository font file was an HTML page rather than a valid TTF. Replaced it with the official Instrument Sans variable TTF from the Google Fonts repository.
- Screenshot 1 was sanitized to remove the personal name and QA titles. It uses the fictional name Jordan.

## Verified exports

| Asset | Export | Result |
| --- | --- | --- |
| Master icon | 1024 × 1024 PNG | Opaque |
| Apple icon | 1024 × 1024 PNG | Opaque, square, no rounded corners |
| Google Play icon | 512 × 512 PNG | Opaque |
| Feature graphic | 1024 × 500 PNG | Opaque |
| Google Play screenshots | 8 × 1080 × 1920 PNG | Opaque, real Android UI |
| Transparent logos | 512 × 512 and 256 × 256 PNG | Alpha present |
| Small icons | 192, 64 and 32 px PNG | Opaque |
| Android adaptive foreground and monochrome | 432 × 432 PNG | Alpha present |
| iOS screenshot layouts | 1320 × 2868, 1242 × 2688 and 2064 × 2752 SVG | Templates only |

All eight promotional compositions were reviewed in `screenshots-contact-sheet.jpg` for clipping, legibility, spelling and LUMA capitalization. The feature graphic and icon sheet were also visually reviewed. The screenshots show implemented screens: Today, sermon recap, note input, devotional, Bible Study, Plans, Scripture memory and reflection.

Validation commands: `flutter analyze` passed with no issues; `flutter test` passed all 33 tests; `flutter build apk --debug` succeeded. All 35 SVG files parsed as XML, and the exported PNG dimensions and opaque/transparent modes were checked programmatically.

## Official store specifications checked

- [Google Play preview asset requirements](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en): 512 px icon, 1024 × 500 feature graphic, and phone screenshots in PNG/JPEG with no alpha. Four or more 1080 × 1920 portrait screenshots are recommended for promotional eligibility.
- [Apple screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications): 1320 × 2868 and 1242 × 2688 are accepted portrait iPhone sizes; 2064 × 2752 is accepted for 13-inch iPad. Actual iOS/iPad captures remain pending.

## Still requiring verification

- Capture and visually review eight real iOS screenshots for the chosen iPhone size. Capture iPad screens if iPad support remains enabled. The provided Apple SVG layouts are not iOS screenshots.
- Confirm `/privacy` displays a complete public policy and provide a verified support URL. The queried routes returned the same generic app shell, so their content could not be confirmed.
- Test launcher icon and splash on a Samsung device. `adb devices` reported no attached device during this work.
- Review store copy and screenshots with the client, including whether the current book and cross mark remains the approved launcher identity.
- Confirm final Android screenshot content against the release build and Play Console preview, including the intentionally sanitized Today example.
