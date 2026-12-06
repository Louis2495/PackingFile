# PackingFile

PackingFile is an offline-first iOS travel organizer. Create a trip, pick applicable activities, and get a packing list that adapts to the number of travelers, trip length, laundry, accommodation, transport, and expected weather.

## Run in Xcode

1. Open `PackingFile.xcodeproj` in Xcode.
2. Select the shared **PackingFile** scheme and an iPhone simulator running iOS 16 or later.
3. Run with **⌘R**. Run the tests with **⌘U**.

The project targets iOS 16 and uses Swift 5.7-compatible syntax and APIs intended for Xcode 14.2. It has no third-party build dependencies. For installation on a device, select a signing team and use a unique bundle identifier as needed.

Use **Home → Plan a trip** to generate your first list. Try beach and ski trips with the same dates to see the difference. Edit an item to adjust quantities, assign a bag, or flag it for purchase. Use the trip’s overflow menu to export the list.

## Permissions and weather

- Select a supported destination when planning a trip. Its daily forecast loads automatically in **Overview** and displays U.S. units. Dates outside Apple Weather’s forecast window use manual expected conditions when provided.
- Enable WeatherKit for your explicit App ID in the Apple Developer portal and sign the app with that team. WeatherKit uses the selected destination’s coordinates and requires neither an API key nor device location permission. Live forecasts require a signed, provisioned device build and a network connection.
- Document photography asks for camera permission on an available device. Files and photo imports use the system pickers. Reminders request permission when scheduled and remain visible in the timeline if alerts are denied.

## Exports

The trip menu exports trip metadata as JSON and packing lists as PDF or CSV. Export individual originals from the document list. Imports are limited to 50 MiB per attachment.

## Current scope

- Forecasts cover the primary destination and dates supported by Apple Weather. Seasonal estimates, multi-stop forecasts, and background refresh are outside this release.

- Reminders support one-time and daily schedules. Luggage is configured per trip. Reusable bag profiles and richer recurrence are future work.
- Document photography preserves an image. Multi-page scanning and OCR are future work. iCloud sync is outside this release.

## Validation

The XCTest target covers the Swift recommendation engine, trip dates, list deduplication, packing progress, ZIP integrity, Core Data reopen, and attachment backup/restore. The macOS workflow uses the shared scheme to build and test on an available iPhone simulator. See [Architecture](ARCHITECTURE.md) for the storage design and a device smoke-test checklist.

## App Store submission

Follow the [release and App Store Connect walkthrough](APP_STORE_SUBMISSION.md). Public support and privacy pages are prepared in [docs](docs/).
