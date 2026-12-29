# Value Brainrot

A free, offline-friendly trade comparison tool for Roblox players. It uses manually entered estimates, rather than a live market feed. It is not affiliated with Roblox or any game.

## Features
- Compare two offers with quantities, compact values (K/M/B/T), and WIN / FAIR / LOSS.
- Keep a personal, searchable item catalog and reuse values in either offer.
- Save and restore completed comparisons in a local history.
- Export and import a versioned JSON backup. Invalid data is rejected before changing the current state.
- Runs without a backend, network requests, registration, Roblox credentials, or installation.

## Run locally
Open index.html in a modern browser. All styles, scripts, and calculation logic are bundled into the single file. Browser storage is used where available; export backups to transfer your data or preserve it across browsers.

Example items and values are explicitly fictional. The user's estimates must be in the same unit. FAIR means the difference is within 5% of the total value offered; the tool does not verify market demand or item authenticity.

## Verify the logic
With Node.js installed, run npm test (or node test.cjs). No dependencies are required. The tests exercise numeric parsing, zero and overflow boundaries, quantities, verdicts, catalog rules, history snapshots and backup validation. UI behavior is checked independently in the browser.

## Data and privacy
The app stores at most 100 catalog entries and 30 saved trades in your browser and does not upload data. Exported JSON contains the entries and trades you choose to save. Keep exports private if they contain private notes or names. A replacement import requires confirmation.

## Contributing
See CONTRIBUTING.md. Real fixes, new tests, accessibility improvements and localization are welcome. Avoid unverifiable price data, fake popularity claims, requests for credentials, and automated contribution spam.

## License
MIT. See LICENSE. The project was developed with AI assistance; its behavior and limitations are documented rather than claiming any external adoption.
