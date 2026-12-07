# Microsoft Store — English listing

Prepared on **5 December 2026**, Africa/Malabo. Client version: **0.3.0**. Tested QA MSIX package version: **1.3.0.0**.

**Status: copy prepared for review; not published or certified.** “Store listing copy” contains the proposed customer-facing text. Delivery notes are internal. [Current native acceptance](../docs/ACCEPTANCE-0.3.0.md) passed on Windows Server 2025 in run **47552471330**: 161 Windows tests, 43 PHP assertions, Android interoperability, installer, portable and QA MSIX. Physical Windows 11, a real account, WACK and production Store identity/certification remain pending. Historical 0.2.0 results do not certify this release.

## Store listing copy

### Product name

Un Millón de Anuncios

21 characters. The name must match a name reserved in Partner Center; the reservation has not been confirmed.

### Short description

Browse saved listings and prepare your posts, even when you are offline.

72 characters.

### Description

Un Millón de Anuncios helps you browse listings and prepare posts on your computer, even without an internet connection.

The app includes an initial collection of 37 public listings in Spanish, their 37 photos and 22 saved pages from the website. Explore this content from the first launch, search the saved listings and keep favorites on your computer. The included content is a snapshot dated 4 December 2026. Prices, availability and statistics change when new information is received from the server.

Prepare a listing at your own pace. Create a guest draft, fill in its fields and add files. Your work is kept locally so you can continue later. After connecting your account, create a copy for that account while keeping the original guest draft. Sending the copy requires an internet connection, an authorized account and your confirmation. Receipt and approval depend on the server and moderation; saving or copying a draft does not publish it.

Import and export supported drafts and attachments as UMA-Draft ZIP files to continue your work between Windows and a compatible Android client. Each import creates a local copy for you to review before sending it. Exported ZIP files are not encrypted and contain the selected text and files, so keep them private. They do not contain your account and are not a full application backup.

Set local reminders to continue a draft. Reminders work while the app is open or in the system tray and do not need an internet connection. If you fully exit the app, overdue reminders are checked when you open it again. The account view shows the last valid saved copy of your profile, listings, requests and reservations, with section dates and status. You must first authorize the account and receive that information while connected.

Downloaded public pages retain their layout and supported resources. An incomplete download preserves the previous copy. Directory, community and job filters operate on saved content. Transport locations can be entered and exchanged manually; the initial copy contains no transport offers and does not provide GPS or live availability. The contact form prepares text for review and copying. Website, map and WhatsApp links open only when you select them and do not send messages automatically.

The welcome guide and interface/form controls are available in Spanish, French, English, Portuguese, Chinese and Arabic. The initial listings, saved pages and original subcategory names are in Spanish. Selecting another interface language does not automatically translate all saved content.

You can read notices that have already been downloaded. The app retrieves new information while it is running and connected, including when you leave it in the system tray. It does not receive notices when the application has fully exited or the computer is off.

Favorites are stored on this computer and are not synchronized with website favorites. First-time account authorization, sending listings and receiving updated content require an internet connection.

### Features

- An included collection of 37 public Spanish-language listings with local photos.
- Search and filters for saved listings.
- 22 included public pages for offline reading.
- Local page filters, carousels and contact text preparation.
- Guest drafts with attachments, with an explicit account-copy action that preserves the original.
- UMA-Draft ZIP import/export for supported Android draft interchange.
- Local draft reminders, with overdue reminders checked after reopening.
- The last valid saved account sections, with dates and status.
- A local queue for submissions explicitly authorized with your account.
- Favorites and preferences stored on your computer.
- Previously downloaded notices and connection status.
- A persistent welcome guide and interface/form controls in six languages.

### Proposed search terms

Classifieds; marketplace; Equatorial Guinea; products; services; drafts; offline.

Seven terms or phrases. Review their relevance in the final submission form.

### Website and contact

| Field | Verified URL |
| --- | --- |
| Website | https://unmillondeanuncios.online/ |
| Support | https://unmillondeanuncios.online/contacto/ |
| Privacy policy | https://unmillondeanuncios.online/privacidad/ |
| Terms of use | https://unmillondeanuncios.online/terminos/ |

## Delivery notes — do not paste into the public description

### Partner Center details still needed

- A verified developer account and reserved product name.
- The exact `Identity/Name`, `Identity/Publisher` and `PublisherDisplayName` values from **Product identity**. Do not infer them from the domain or brand.
- Proposed category: **Shopping**, subject to the available Partner Center category.
- Download price, markets, release timing and age rating: to be completed in Partner Center. This document does not set them.
- A demo account and instructions for testing connected features: pending. Keep credentials and tokens out of this repository.

### Screenshots and listing assets

Authentic 0.3.0 screenshots were **generated and checked**, as **1440 × 900** PNGs: `store-home.png`, `store-catalog.png` and `store-settings.png`. Separate sets show the unpacked EXE and installed QA MSIX with guest profiles. Additional scenes proposed below require their own captures and are not represented as already included.

| Screenshot | Proposed caption | Required content |
| --- | --- | --- |
| Offline catalog | Browse included content from the first launch. | Saved listings, a local photo, the content language and snapshot date. |
| Local search | Find a listing among your saved content. | A real search query and its matching result. |
| Guest draft | Prepare a listing and continue later. | A local draft and attachment using test data without private information. |
| Settings and connectivity | Check connection status and downloaded content. | Settings actually available in the delivered version. |

Do not advertise ARM64, x86, immediate offline publication, offline payments, fully translated listings, complete Android parity, website favorite synchronization, live GPS, messages sent by the local contact form, notifications after the process exits or automatic EXE updates. Portable and QA MSIX have native acceptance evidence in the 0.3.0 report; that result does not establish Microsoft Store availability. The QA MSIX cannot be submitted as a production candidate; production identity and WACK remain pending.

The Windows editor allows up to twelve attachments, 64 MiB per file and 100 MiB combined, subject to any smaller server limit. UMA-Draft interchange uses stricter limits: 25,000,000 bytes per file, 100,000,000 attachment bytes and 101,000,000 bytes per ZIP. JPEG, PNG, GIF, WebP, AVIF, MP4 and WebM are supported; HEIC/HEIF, MOV and 3GP are rejected. Import does not transfer sessions or publishing consent and preserves the source archive. See [DRAFT-TRANSFER.md](../docs/DRAFT-TRANSFER.md).

NSIS, portable and MSIX use separate profiles. Copying the executable or its data folder does not automatically transfer encryption keys between users or computers. Windows Bridge 0.1.1 is prepared but **has not been deployed** by this release work; connected features need verification with the actual service and an authorized account. See [PAGE-ACTIONS.md](../docs/PAGE-ACTIONS.md) and [PARIDAD-ANDROID-WINDOWS.md](../docs/PARIDAD-ANDROID-WINDOWS.md) for page controls and remaining Android differences.

### Privacy and content review

The privacy, terms and contact URLs were retrieved from the official website and checked against the bundled project pages. The public privacy page does not specifically describe Windows application storage. The publisher must review its desktop coverage before submission; an accessible URL alone does not establish that coverage.

The user-content reporting or detection mechanism and the test account also require review. See [SUBMISSION-NOTES.md](SUBMISSION-NOTES.md) for findings, sources and certification notes.

### Sources

- [Product identity in Partner Center](https://learn.microsoft.com/en-us/windows/apps/publish/view-app-identity-details).
- [MSIX Store readiness checklist](https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist).
- [Screenshot and image requirements](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/screenshots-and-images).
- [0.3.0 functional documentation](../README.md) and [current acceptance record](../docs/ACCEPTANCE-0.3.0.md).
- [0.2.0 acceptance: historical evidence only](../docs/ACCEPTANCE-0.2.0.md).

