# PackingFile

PackingFile is an offline-first iOS travel organizer. Create a trip, pick applicable activities, and get a packing list that adapts to the number of travelers, trip length, laundry, accommodation, transport, weather and your packing profile.

## Run in Xcode

1. Open `PackingFile.xcodeproj` in Xcode.
2. Select the shared **PackingFile** scheme and an iPhone simulator running iOS 16 or later.
3. Run with **⌘R**. Run the tests with **⌘U**.

The project targets iOS 16 and uses Swift 5.7-compatible syntax and APIs intended for Xcode 14.2. It has no third-party build dependencies. For installation on a device, select a signing team and use a unique bundle identifier as needed.

Use **Home → Create a trip** to generate your first list. Try beach and ski trips with the same dates to see the difference. Edit an item to adjust quantities, assign a bag, or flag it for purchase. Use the trip’s overflow menu to export the list or save it as a template.

## Permissions and weather

- Optional forecasts use Open-Meteo geocoding and forecast endpoints. No API key is needed for eligible use of the public service. Review [Open-Meteo’s terms](https://open-meteo.com/en/terms) before a commercial release.
- A forecast lookup asks before sending a destination query or approximate coordinates. Only the current-location lookup needs iOS location permission. Saved data and a manual weather override are available offline.
- Document photography asks for camera permission on an available device. Files and photo imports use the system pickers. Reminders request permission when scheduled and remain visible in the timeline if alerts are denied.

## Backups and exports

Use **Profile → Export full backup** and save the ZIP somewhere you control. The archive contains a versioned JSON manifest and the original saved attachments. Backups are unencrypted. Restoring replaces the current library after validation. The app imports its own uncompressed ZIP format, with a 256 MiB archive limit. File imports are limited to 50 MiB per attachment. Documents are optional. Keep a separate copy of important files.

The trip menu exports trip metadata as JSON and the packing list as PDF or CSV. Export individual originals from the document list. A full backup includes attachments.

## Current scope

- Forecasts only cover dates available from Open-Meteo. Automatic seasonal climate estimates, humidity-based recommendations, multi-stop forecasts, WeatherKit, and background refresh are future work. Significant changes are detected when you explicitly refresh the same forecast.
- Personalization uses editable saved preferences and explicit suggestions based on packing history. Automatic learning for removals and quantity changes, template usage analytics, and a global date-range filter are future work.
- Reminders support one-time and daily schedules. Luggage is configured per trip. Reusable bag profiles and richer recurrence are future work.
- Document photography preserves an image. Multi-page scanning and OCR are future work. iCloud sync is outside this release.

## Validation

The XCTest target covers the Swift recommendation engine, trip dates, list deduplication, packing progress, ZIP integrity, Core Data reopen, and attachment backup/restore. The macOS workflow uses the shared scheme to build and test on an available iPhone simulator. See [Architecture](ARCHITECTURE.md) for the storage design and a device smoke-test checklist.
