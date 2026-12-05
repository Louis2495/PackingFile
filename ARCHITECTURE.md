# Architecture

`Domain.swift` contains the Swift value types used by views, recommendations and backup manifests. `TripStore` is the main-actor observable view model and persistence boundary. Editors work on drafts and submit changes through the store.

The Core Data model is declared in code in `TripStore.swift`. Trips own ordered packing items, reminders, bags and document records through inverse relationships. Delete rules cascade from a trip. Templates and the packing profile are independent records. Each record has a UUID and an encoded payload. Traveler details, additional destinations, category names, shopping fields, bag assignment identifiers, weather and trip notes are embedded values inside their owning records. A commit updates the store before publishing the new view state. A failed save rolls back the Core Data context.

`Recommendations.swift` operates on plain Swift values. It derives quantities from travelers, duration, clothing preferences and laundry cadence, then merges activity, transportation, accommodation, weather, personal and template rules by normalized name. Manually refreshing recommendations adds missing entries while preserving edits, packing state, and deleted items.

`TravelServices.swift` handles local notification scheduling and, in Debug builds, consent-gated weather requests and optional location. Media use app-support files under generated names. The database stores attachment metadata. Backup validation checks the archive structure, entry checksums, manifest version, record identifiers and required attachments. Restore stages copies under fresh names and saves the replacement database before retiring previously referenced files. A crash can leave unreferenced files, but the active database does not depend on files written after its save.

## Device smoke tests

- Create a ski trip and a beach trip. Check the different recommendations. Edit dates, toggle packing, add a custom item, reorder it, and confirm both trips survive relaunch.
- Assign an item to luggage, enter unit weight, check it off, and compare the estimated packed weight with the expected total. Flag an item for purchase and confirm its status and costs.
- With network access disabled, reopen saved trips and export PDF and CSV. In Debug, with network access enabled, look up a destination in the forecast window and check the date coverage.
- On a device, deny and then allow notification and camera permissions. Test location permission separately in Debug. Confirm the weather and timeline remain usable after a denial. Schedule a near-term alert and verify delivery outside the app.
- Import a PDF and a photo. Export each original. Export a backup, change the library, and restore it. Confirm the prior trips and attachments reappear. Try a corrupted backup and check that the active library remains available.
