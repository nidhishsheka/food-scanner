# Privacy

Food Scanner has no account, no ads, no analytics of its own and no server of its own.

## Food for me

Mobile stores saved profile notes, exclusions, dietary instructions, selected lab readings, links and diary entries separately in platform secure storage. Use **Delete all private data** inside Food for me before giving away a phone. Deleting an app may leave keychain entries. Android backup is disabled in the manifest. Files you select remain wherever you obtained them. Pickers and operating systems may cache temporary copies. The app attempts to remove its temporary rendered pages after reading. Avoid entering personal information into product names, feedback, public labels or questions sent to AI.

The plan is never supplied automatically to the product AI, benchmark, feedback or Open Food Facts. The web preview only retains a plan in memory during the current session. Use fictional records for testing.

## Stays on your phone

- Your scan history, products you entered, categories you changed and corrections to label readings (SQLite database in the app's storage; deleted when you uninstall).
- Label photos. They are read on the phone (Google ML Kit text recognition) and not stored or uploaded by the app.
- AI settings and API key, in the phone's secure storage (Keychain / Android Keystore).
- Benchmark records (only if you turn benchmark mode on): label photos, the text read from them and the values you checked. They stay on the phone until you export them yourself, and "Delete records" removes them.

In the web preview, history is kept in memory and gone when you close the tab.

## Leaves your phone, and only when you act

| When | What is sent | To |
|---|---|---|
| You scan or type a barcode | the barcode | Open Food Facts (`world.openfoodfacts.org`) |
| You tap "Find better options" | the product's category | Open Food Facts |
| You share a label (opt-in, per product, with your consent) | the label values, ingredients and pack size you confirmed, with the barcode, under your own Open Food Facts account | Open Food Facts. Your password is used for that request only and not stored |
| You use AI explanations (off by default) | the product's facts sheet (see `docs/AI_SPEC.md`) and your question | the AI service you chose, under its own privacy policy |
| Product images | image URLs from Open Food Facts are loaded from their servers | Open Food Facts |
| You send feedback | what you write, plus the app version and, from a result, the product, barcode and what the app showed (you see it all before sending) | the email address or GitHub page you choose |
| Barcode scanning and label reading run | anonymous usage statistics from Google ML Kit: which feature ran, how long it took, success or failure, device model and OS version. Not photos, not barcodes, not text | Google (Firebase logging) |

**About ML Kit's statistics.** Barcode scanning and label reading use Google ML Kit, which runs on the phone. ML Kit itself reports anonymous usage and performance statistics to Google; this is built into the library, not added by this app, and the app has no switch to turn it off. Google describes it in ML Kit's terms (https://developers.google.com/ml-kit/terms).

Open Food Facts' privacy policy: https://world.openfoodfacts.org/privacy. Their servers see your IP address, as with any website. Requests identify the app (`User-Agent: FoodScanner/<version>`), not you.

## Permissions

- Camera: barcode scanning and label photos.
- Photos: picking a label photo from your gallery (Android uses the system picker, no permission needed).
- Internet: the requests above.
