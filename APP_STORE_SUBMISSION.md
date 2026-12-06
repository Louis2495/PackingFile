# Submit PackingFile 1.0 to the App Store

This walkthrough assumes a free, public, English (U.S.) launch on iPhone and iPad with no in-app purchases, accounts, ads or tracking. It uses the **Release** configuration, which supports manual weather conditions and automatic forecasts from Apple Weather. Use your own legal, contact and regional information wherever this guide says so. App Store Connect can show additional fields based on your account and storefronts.

## 1. Prepare your developer team and build

1. Use a Mac with an Xcode release that meets Apple’s current upload requirements. Apple’s requirement effective April 28, 2026 is the iOS 26 SDK or later for iOS uploads. Check the requirements page immediately before upload. The app’s minimum supported OS is still iOS 16. [Apple upload requirements](https://developer.apple.com/news/upcoming-requirements/)
2. In [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list), choose **Identifiers → + → App IDs → App**. Enter **Description** “PackingFile” and **Bundle ID** “Explicit” → `com.louis2495.packingfile`. Enable **WeatherKit** on the App ID. Leave other optional capabilities off. If this ID is unavailable, register a unique one and use it in both Xcode and App Store Connect.
3. Open `PackingFile.xcodeproj` and select the app target **PackingFile → Signing & Capabilities**. Enable **Automatically manage signing** and pick your paid developer **Team**. Confirm **Bundle Identifier** matches the registered identifier. In **General** set **Version** to `1.0` and **Build** to `1` for the first upload. Increment the build number for replacements.
4. Run the build on an iPhone and iPad, ideally including a device on the oldest iOS version you support. Test creating a trip, changing and packing an item, importing and opening a PDF, photographing a document, receiving a personal reminder, exporting a packing list, and viewing a forecast for a supported destination in the next few days. Repeat the core flow in Airplane Mode. Check portrait and landscape on iPad. An unsigned CI archive does not validate your signing or physical-device behavior.
5. In Xcode choose the shared **PackingFile** scheme and **Any iOS Device (arm64)**. Choose **Product → Archive**. Keep the archive in Organizer for step 3. There are no release API keys, accounts or environment secrets to configure.

## 2. Publish and verify your public URLs

The repository contains the website, privacy policy, and support page in `docs/`. On GitHub, open **Settings → Pages → Build and deployment**. Choose **Deploy from a branch**, **main**, and **/docs**, then **Save**. Enable **Issues** in repo settings if using the provided support link. Verify all three URLs and their support links in a signed-out browser. If Pages is unavailable for the repository, host the same directory on a public HTTPS site and use those URLs instead. Also update the privacy policy link in `PackingFile/Views/LibraryViews.swift` and rebuild. On your device, open **Home → Settings → Privacy & Data → Full privacy policy** and verify that it loads.

| App Store Connect field | Value after confirming the page works |
| --- | --- |
| Support URL | `https://louis2495.github.io/PackingFile/support.html` |
| Privacy Policy URL | `https://louis2495.github.io/PackingFile/privacy.html` |
| Marketing URL | `https://louis2495.github.io/PackingFile/` or leave blank |
| Privacy Choices URL | Optional. Use the published privacy policy URL, which explains export and removal, or leave blank. |

Add a monitored email address or a private contact form to the support page before submitting. The included GitHub link is for public reports and requires a GitHub account. Keep private documents and backups out of public issues.

## 3. Create the app record

In [App Store Connect](https://appstoreconnect.apple.com/apps), open **Apps → + → New App** and enter these values.

| Field | Enter |
| --- | --- |
| Platforms | iOS |
| Name | PackingFile. If unavailable, choose an available name and use it consistently in your listing and app branding. |
| Primary Language | English (U.S.) |
| Bundle ID | PackingFile’s registered explicit ID, normally `com.louis2495.packingfile` |
| SKU | `packingfile-ios-001` |
| User Access | Full Access if you want your team’s eligible users to see it. Choose Limited Access and select users if your organization requires it. |

Once the app record exists, return to Xcode Organizer. Select the new archive, choose **Validate App** if offered, then **Distribute App → App Store Connect → Upload**. Use automatic signing, upload symbols if offered, and resolve Organizer validation errors before proceeding. [Apple app record guide](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/) · [Apple upload guide](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/)

## 4. General app information and availability

| Field or section | Enter or choose |
| --- | --- |
| Localizable Name | PackingFile |
| Subtitle | Smart travel packing lists |
| Primary Category | Travel |
| Secondary Category | Productivity |
| License Agreement | Use the Apple Standard License Agreement unless you have a reviewed custom agreement. |
| Content Rights | The app displays Apple Weather forecasts under your WeatherKit agreement. If asked whether the app includes third-party content, identify that content and confirm you have the necessary rights under the agreement. |
| Age Rating | Complete the questionnaire using the answers below. Let Apple calculate the rating. Leave Made for Kids off and use the calculated rating without an override unless your distribution requires a higher age. |
| App Pricing | Free / $0.00. If a base country or region is required, use your actual base storefront. |
| Distribution method | Public App Store. Leave private/custom distribution off. |
| iPhone and iPad Apps on Apple Silicon Macs | If shown, opt out for the initial release unless you have tested this build on Apple silicon. |
| iPhone and iPad Apps on Apple Vision Pro | If shown, opt out for the initial release unless you have tested the compatible app on visionOS. |
| Availability | Select only countries and regions where you want the app available and can meet local requirements. Do not select regions just to complete the form. |
| EU Digital Services Act | If distributing in the EU, declare your actual trader status under the DSA. Traders provide verified contact information Apple displays publicly. If you cannot complete the applicable requirements, leave EU storefronts unavailable until resolved. |
| Regional licenses or declarations | Supply required documents only for storefronts you select and only if they apply to your actual distribution. |
| App Accessibility | Optional where shown. Disclose only features you have verified against Apple’s definitions, such as VoiceOver or Dark Interface. Leave unverified claims unset. |
| App-specific shared secret, Game Center, In-App Purchases, Subscriptions, custom pages, and in-app events | No setup for this release. |
| Alternative distribution, app transfer, or App Store pre-order | Leave off unless you separately intend to use them. |

For the age-rating form, choose **No** for parental controls, age assurance, unrestricted web access, public user-generated content, messages or chat, and advertising. For each listed content frequency use **None** for profanity or crude humor, horror or fear, substance references, medical or treatment information, sexual content or nudity, violence or weapons, gambling or simulated gambling, contests, and loot boxes. The app stores private files chosen by a device user and includes no public posting or messaging. If Apple presents a new item, answer based on the features in the Release binary. [Apple age ratings](https://developer.apple.com/help/app-store-connect/manage-app-information/set-an-app-age-rating/) · [Apple EU trader status](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements/)

## 5. App Privacy and export compliance

1. In **App Privacy**, enter the verified **Privacy Policy URL**, then choose **Get Started → No, we do not collect data from this app**. Publish the answers. PackingFile has no analytics SDK or developer server. Apple Weather receives the fixed coordinates of the selected destination when Overview loads. The app does not request device location. Verify your privacy answers against your current Apple Developer agreements and this implementation before publishing. [Apple privacy details](https://developer.apple.com/app-store/app-privacy-details/)
2. In **Build** or **App Encryption Documentation**, if asked whether the app uses non-exempt encryption, answer **No** for this Release archive. It does not implement custom encryption and its ZIP exports are unencrypted. The archive carries `ITSAppUsesNonExemptEncryption = NO`. If the form instead offers cryptography categories, choose the option corresponding to none of the listed non-exempt algorithms for this binary. [Apple export compliance](https://developer.apple.com/help/app-store-connect/manage-app-information/overview-of-export-compliance/)

## 6. Fill in iOS App Version 1.0

| Field | Enter |
| --- | --- |
| Version | `1.0` |
| Promotional Text | Pack for your plans with custom checklists, luggage assignments, shopping lists, and travel documents you can access offline. |
| Description | Paste the text below. |
| Keywords | `trip,checklist,luggage,suitcase,vacation,travel planner,carry on,gear,organizer,reminders` |
| Support URL | Use the publicly verified support URL from step 2. |
| Marketing URL | Optional. Use the publicly verified landing page URL or leave blank. |
| Copyright | `2026 <your legal rights-holder name>`. Replace the placeholder with the person or company that owns the app. |
| What's New in This Version | Leave blank for the first release if unavailable. If the form asks, enter `Initial release of PackingFile.` |
| Routing App Coverage File | Leave blank. PackingFile does not offer directions. |
| iMessage, watchOS, and other platform assets | Leave blank. There are no companion targets in this submission. |
| Build | Select processed build `1.0 (1)`, or the latest replacement build you actually verified. |
| App Store Version Release | Manually release this version. This gives you a final chance to verify the listing after approval. |
| Phased Release | Leave off. Phased release applies to updates. |

**Description to paste**

> Create a packing list that fits the trip you’re taking. PackingFile uses your travel dates, activities, number of travelers, laundry access and packing preferences to suggest what to bring.
>
> - Plan for beach days, ski trips, business travel, camping and more.
> - Check off items, adjust quantities and see what’s left to pack.
> - Assign items to bags and estimate packed weight.
> - Organize shopping, travel documents and local reminders.
> - Export packing lists as PDF or CSV.
>
> Your trips and checklists work offline. No account required.

### Screenshots and app previews

Upload actual Release-build screenshots. Capture the Home dashboard with an example trip, a partially packed checklist, a trip overview showing expected conditions, and luggage or the preparation timeline. Use fictional names and sample files, with screen state you can reproduce. Keep private photos and real documents out of the screenshots.

- **iPhone:** Upload to the required large iPhone slot shown by App Store Connect. A 6.9-inch simulator screenshot in portrait is commonly **1320 × 2868**. Use the matching slot and verify that its accepted sizes include your screenshot.
- **iPad:** The app supports iPad, so include the required 13-inch set. A 13-inch iPad Pro simulator can capture **2064 × 2752** in portrait. Verify the current accepted sizes before upload.
- Upload at least one screenshot per required device family. Four per family show the core workflow. Optional localized sets and video app previews can be left blank. The app icon comes from the uploaded archive.

In Simulator, use **File → Save Screenshot** or **⌘S**. Upload the PNGs in **Previews and Screenshots** without resizing, stretching, or adding device frames. [Apple screenshot requirements](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/)

## 7. App Review Information and submit

| Field | Enter |
| --- | --- |
| Sign-in required | No. Leave username and password blank. |
| First name and last name | Your App Review contact’s real name |
| Phone number | A monitored phone number with country code |
| Email | A monitored email address for your App Review contact |
| Notes | Paste the notes below. |
| Attachment | Optional. Leave blank unless Apple asks for supporting material. |

**Review notes to paste**

> PackingFile works offline and requires no sign-in. To try the core flow, tap Plan a trip on Home, choose a supported destination and dates, and select a trip type such as Skiing or Beach vacation. Tap Build packing list to open the checklist. Tap an item’s circle to mark it packed or tap its name to edit it. Open Overview to see the forecast load automatically for in-range dates. Swipe sideways through daily weather cards. Use the trip tools button for shopping, documents, timeline and luggage. Camera access is optional for photographing documents. Local notifications are optional for reminders. Home offers Settings and personal reminders. Settings includes Privacy & Data and a reminder alerts switch.

Save the listing, finish any account-specific agreement or compliance banners, add the app version for review, review the submission summary and select **Submit to App Review** when you are ready. If you want another person to test before review, use TestFlight with the same Release archive. On approval, inspect the listing and choose **Release This Version** for manual release. [Apple submission guide](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-app/)
