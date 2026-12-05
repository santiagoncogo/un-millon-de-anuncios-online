# Microsoft Store — submission preparation and reviewer notes

Prepared: **5 December 2026**, Africa/Malabo. Client **0.3.0**; tested QA MSIX package **1.3.0.0**, architecture **x64**.

**Preparation record, not a submitted or certified listing.** No account reservation, production signing, WACK success, Windows 11 acceptance or Microsoft approval is asserted here. Build and acceptance outcomes must be recorded against the actual artifact before this document is used for submission. Credentials, private keys and account tokens must not be committed.

The [current acceptance record](../docs/ACCEPTANCE-0.3.0.md) records successful run **47552471330**, commit `fbb3d395c1a4eb966458b8cac98bb818b77359fd`: **161 Windows tests, no failures or skips; 43 PHP assertions**, original Android Java interoperability, portable persistence, the actual NSIS 0.2.0→0.3.0 upgrade, and installed QA MSIX activation/persistence with native Windows identity and DPAPI. This ran on **Windows Server 2025**. Physical Windows 11, WACK, real-account testing and Store certification/submission remain pending. [ACCEPTANCE-0.2.0.md](../docs/ACCEPTANCE-0.2.0.md) is historical evidence only.

## 1. Distribution decision

The complete EXE and portable have passed their native acceptance, and the QA MSIX has passed packaging, installation and native activation. Prepare a separate production-identity MSIX for Store. These recorded tests do not constitute Store certification.

For MSIX Store submission, Microsoft re-signs the package after certification; a purchased CA code-signing certificate is not required for this channel. A development certificate is suitable only for controlled local testing. For the EXE/MSI Store route, the installer and its PE files require CA-backed signatures, an immutable versioned HTTPS download URL, silent installation and a complete offline installer. The unsigned EXE must not be submitted through that route as if it complied. Sources: [MSIX requirements](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements), [EXE/MSI requirements](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msi/app-package-requirements), [signing options](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/code-signing-options).

## 2. Product identity and account

| Required item | Current status |
| --- | --- |
| Developer account verification | Not established by this repository. |
| Reserved app name | Proposed: Un Millón de Anuncios; reservation unconfirmed. |
| `Package/Identity/Name` | Obtain exact value from Partner Center; not the marketing name. |
| `Package/Identity/Publisher` | Obtain exact value from Partner Center; do not invent a `CN=` value. |
| `Package/Properties/PublisherDisplayName` | Obtain exact value from Partner Center. |
| Store product ID | Obtain after product creation; used for Store links, not as the manifest name. |
| Package version | Tested QA package: `1.3.0.0`; separate from client `0.3.0`. Production identity remains pending. |
| Price, markets and release timing | Publisher decisions not recorded here. |
| Age rating | Complete the IARC questionnaire for the real app and user-generated content. |

Manifest identity values must match Partner Center exactly, including capitalization and punctuation. Four-part package versioning is required; the chosen version leaves the last component at zero and has a nonzero first component. See [product identity](https://learn.microsoft.com/en-us/windows/apps/publish/view-app-identity-details) and [package version requirements](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/app-package-requirements).

Microsoft's current account policy requires a Company account for business or professional activity. The public terms identify Multiservicios Vero S.L.; that website statement is not proof of the Partner Center account's legal identity or publisher value. The owner must use the verified legal identity. Registration availability for a developer based in Equatorial Guinea has not been established here; a supported sales market is not proof of registration eligibility. See [account preparation](https://learn.microsoft.com/en-us/windows/apps/publish/prepare-developer-account) and [Store policies, sections 10.14 and 11.11](https://learn.microsoft.com/en-us/windows/apps/publish/store-policies).

## 3. Functional scope for reviewers

The application is an Electron desktop client for https://unmillondeanuncios.online/ with bundled public content and local draft storage. No separate Node.js or Python installation is intended for end users.

- The initial public snapshot is dated **4 December 2026** and includes **37 Spanish-language listings with their 37 local photos**, plus **22 public pages**.
- The initial catalog can be searched without account authorization or network access. Saved content is a dated copy; prices, statistics and availability are not represented as live while offline.
- Guests can create local drafts and attach local files. Private data is encrypted with a key protected by the Windows user profile.
- After account authorization, **Copiar a esta cuenta** explicitly creates a new account-owned copy of a guest draft, with new draft and attachment identifiers. The original guest draft and its attachments remain available. It is not an ownership reassignment, and copying does not authorize a submission.
- UMA-Draft ZIP v1 import/export transfers supported drafts and attachments between Windows profiles and compatible Android clients. The compatibility implementation uses the recovered original Android 1.4.2 reader and writer. Import creates new identifiers, requires consent to be reviewed, and does not queue or publish the draft. The export is an **unencrypted file**, not a backup of accounts, credentials, favorites, reminders or the whole application. See [DRAFT-TRANSFER.md](../docs/DRAFT-TRANSFER.md) for format and limits.
- The account view retains the last valid account-specific copy of the profile, listings, requests and reservations. Collection limits and each section's status and timestamp remain visible; an unsuccessful refresh does not confirm an empty list. First authorization and new account data require a working server.
- Local encrypted draft reminders work while the app is open or in the tray, without requiring a connection. Due reminders are checked again when the app reopens. They are separate from server notices; there is no independent reminder service after process exit or with the computer off.
- Public page updates preserve sanitized HTML, layout, CSS and permitted resources as one complete generation per page and language. Incomplete downloads retain the previous valid generation. Confirmed private or removed pages are blocked, including their bundled fallback; changing language or clearing the public cache does not bypass that block.
- Saved directory, community and job pages have local filters over the saved cards. Transport locations can be entered and exchanged manually; the included transport copy has no offers and does not provide GPS, live distances or availability. Contact controls prepare text to review and copy; opening the website, Maps or a WhatsApp option requires a separate explicit action and does not send a message automatically. Carousels use the included page content. See [PAGE-ACTIONS.md](../docs/PAGE-ACTIONS.md).
- Actual submission requires network access, a valid authorized account and explicit confirmation. The server handles receipt, moderation and publication. The local welcome guide, draft storage, import and copy actions do not publish an ad.
- Favorites are local. Website favorite synchronization is not implemented.
- Existing downloaded notices can be read offline. New notices require the app to be running and connected, possibly in the tray; there is no reception after process exit or with the computer off.
- The persistent welcome guide and interface/form controls exist in Spanish, French, English, Portuguese, Chinese and Arabic. Included public pages, the initial catalog and the original subcategory names are Spanish. Complete translation of all public content is not claimed.

Implementation details are in [README.md](../README.md), [PUBLIC-PAGES.md](../docs/PUBLIC-PAGES.md), [ACCOUNT-OFFLINE.md](../docs/ACCOUNT-OFFLINE.md), [OFFLINE-REMINDERS.md](../docs/OFFLINE-REMINDERS.md) and the [Android/Windows scope comparison](../docs/PARIDAD-ANDROID-WINDOWS.md). This release does not claim complete Android feature parity. Windows Bridge **0.1.1 is prepared but has not been deployed by this release work**; real account authorization, publishing and remote notices must be verified against the deployed service separately.

## 4. Restricted capability explanation

Proposed reviewer explanation for `runFullTrust`:

> Un Millón de Anuncios is a packaged Electron desktop application. It needs to run its desktop process to render bundled content, maintain its local SQLite database, protect its local encryption key through Windows, read files selected by the user for draft attachments, and communicate with the official site when connected. It operates in the user's context and does not need administrator elevation for normal operation. It does not install a driver or system service.

Verify that statement against the generated manifest and package before submission. Declare only the capabilities used. Do not add `broadFileSystemAccess`, elevation or unrestricted background capabilities merely to avoid diagnosing an integration problem. Restricted capabilities require an explanation in the submission. Source: [app capability declarations](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/app-capability-declarations).

## 5. Reproducible reviewer paths

### Offline path — no account needed

1. Install the actual candidate package on the supported test device. Record package identity, version and artifact hash.
2. Launch the app without network access. Complete the eight-step local welcome guide and language/country choices if shown. Reopening should preserve progress if the guide is not yet complete.
3. Open **Anuncios guardados** / the saved-listings view. Confirm the initial Spanish catalog, snapshot date and a local photograph.
4. Search for a title from that included catalog and confirm a matching result.
5. Open a saved directory or job page and filter its saved cards. Review the saved-copy date and any empty result. On Contact, prepare and copy test text; this action must not submit a message. Do not interpret transport's empty saved copy as an empty live service.
6. Create a guest draft with clearly labeled test data, select an allowed local attachment, save it and add a favorite.
7. Set a local reminder for the test draft. Check the reminder in the app, including recovery after reopening; record visible Windows notification behavior as a separate manual result.
8. Export a UMA-Draft ZIP and import it into an isolated test profile or compatible Android client. Check the copied fields and attachment, new identity and absence of automatic submission. Keep the exported file private because it is unencrypted.
9. Exit the application, including the tray process, then reopen it. Confirm the draft, attachment, favorite, welcome state and reminder remain in their original profile.

This full manual review sequence remains to be performed on the target Windows 11 device. Automated coverage on Windows Server and its limits are recorded in ACCEPTANCE-0.3.0; no Android-device execution is claimed.

### Connected account path — currently blocked on a demo account

**Demo account: pending. No production credentials or fictitious login are provided.** Supply working reviewer access through the protected Partner Center certification notes, not a public repository. Confirm whether external-browser account authorization and any MFA requirements can be completed by reviewers.

Once reviewer access is available, use **Mi cuenta** to authorize the device in the official website. Inspect the saved account sections and their dates. Use **Copiar a esta cuenta** on a guest draft and confirm that the original remains and the new copy is owned by the authorized account. Separately confirm and queue an approved test submission, then verify its receipt and final state. A dedicated test procedure must prevent unwanted public ads; do not instruct reviewers to publish genuine customer information. Also verify renewal of expired authorization, interrupted transfer recovery, account isolation and account-specific notices. An offline account copy is not evidence that the remote collections, preferences or reminders are fully synchronized.

Microsoft requires working test access for login-dependent features and a functioning server. The existing guest path does not establish that all account features are testable. Source: [Store policies, section 10.3](https://learn.microsoft.com/en-us/windows/apps/publish/store-policies).

## 6. Public URLs and observed coverage

The following public URLs were retrieved from the official domain during preparation and checked against `resources/snapshot/bundle.json` and the bundled `privacy.html`, `terms.html` and `contact.html` pages. Retrieval establishes the published endpoints and content inspected, not a legal compliance determination.

| Item | Public URL | Observed coverage / action |
| --- | --- | --- |
| Privacy | https://unmillondeanuncios.online/privacidad/ | Describes platform data categories, use, sharing and user requests. It does not expressly explain Windows local storage. Review desktop coverage before submission. |
| Terms and content rules | https://unmillondeanuncios.online/terminos/ | Includes prohibited content and account/content enforcement. Confirm consistency with the actual service and current limits. |
| Support | https://unmillondeanuncios.online/contacto/ | Public contact page with departments and phone/WhatsApp channels. Verify the linked contact experience from the final Windows package. |

The public contact page lists `info@unmillondeanuncios.online` for commercial enquiries and `msvgerencia@unmillondeanuncios.online` for management and major complaints. The privacy page also lists the latter for data-rights requests. These are existing public addresses; this preparation did not test message delivery or establish a dedicated Windows support service.

The privacy review should cover the desktop client's local drafts, attachments, account tokens, queued submissions, public cache, encryption/key scope, retention and deletion, and the actual uninstall behavior of each distribution channel. Do not promise that removing MSIX preserves the same data as the EXE: package storage and uninstall behavior must be tested. A privacy URL is required for Win32/Desktop Bridge apps. Sources: [Store readiness checklist](https://learn.microsoft.com/en-us/windows/apps/publish/store-readiness-checklist), [packaged desktop storage behavior](https://learn.microsoft.com/en-us/windows/msix/desktop/desktop-to-uwp-behind-the-scenes).

## 7. Content-reporting review

UMA contains user-submitted listings. A focused source review of the Windows renderer, main-process code, bridge and bundled pages did not locate a dedicated report-listing action. The support page and pre-publication moderation do not, by themselves, demonstrate an effective reporting or proactive-detection path for the packaged application.

Before certification, identify and test the actual reporting or proactive-detection mechanism, its review/removal process and the in-app access to content rules. Treat this as an unresolved review item, not a claim that the entire website lacks moderation. Microsoft addresses user-generated content in [Store policies, section 11.12](https://learn.microsoft.com/en-us/windows/apps/publish/store-policies).

## 8. Package tests and evidence required

| Check | Evidence required before calling it passed |
| --- | --- |
| MSIX construction | Manifest identity and version, package architecture, SDK validation, exact artifact hash. |
| Installation and activation | Candidate installed and launched through the packaged entry point, not only the unpacked EXE. |
| Offline resources | Initial catalog, photographs and pages opened with networking unavailable. |
| Windows data persistence | Separate launches recover encrypted drafts, attachments, queue, account collections, import receipt, reminders and welcome/settings state. |
| Android draft interchange | Real original Java reader/writer result, supported fields and media, archive validation and a copied draft that has not been queued. |
| Public pages and controls | Complete resources, preserved last valid copy, private/removed-page blocking, and local controls with no unintended network or message action. |
| EXE-to-MSIX migration or coexistence | Explicit result for profile selection, key recovery and data handling; no silent shared-database assumption. |
| Update and uninstall | Actual NSIS 0.2.0-to-0.3.0 installation and data recovery, plus candidate-specific MSIX behavior. Historical 0.2.0 tests do not establish the new result. |
| WACK | Actual report for the candidate, with every failure understood or corrected. |
| Windows 11 | Real manual acceptance on the target system; Windows Server evidence is identified separately. |
| Accessibility and layout | Keyboard, focus and screen-reader paths checked in the candidate. |
| Connected account features | Working demo access and recorded authorization, submission/receipt and notice results. |

MSIX installation files are read-only, and AppData behavior differs from unpackaged applications. The encrypted profile requires its own migration or coexistence test. See [prepare a desktop application for packaging](https://learn.microsoft.com/en-us/windows/msix/desktop/desktop-to-uwp-prepare) and [migration to a Store package](https://learn.microsoft.com/en-us/windows/apps/distribute-through-store/how-to-transition-users-from-your-web-unpackaged-app-to-store-packaged-app).

WACK must run in an active user session, not Session 0. It can test an installed package or use `appcert.exe test -appxpackagepath <package> -reportoutputpath <report>`, following `appcert.exe reset`. If the environment cannot run WACK, record that limitation and do not convert a skipped check into success. Source: [Windows App Certification Kit](https://learn.microsoft.com/en-us/windows/uwp/debug-test-perf/windows-app-certification-kit).

## 9. Listing assets

Spanish and English copy is prepared in [LISTING.es-ES.md](LISTING.es-ES.md) and [LISTING.en-US.md](LISTING.en-US.md). Neither file is an approved Store listing.

Authentic client 0.3.0 PNG screenshots were generated and checked at **1440 × 900**: `store-home.png`, `store-catalog.png` and `store-settings.png`, with separate sets from the unpacked EXE and installed QA MSIX. They use guest profiles and are included with the acceptance artifacts. Use PNG files at least 1366 × 768 for desktop, no more than 50 MB each; Microsoft requires at least one and supports up to ten desktop screenshots. Suggested scenes and captions are in the listing files. Validate image bytes and dimensions rather than changing file extensions. Source: [screenshots and images](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/screenshots-and-images).

## 10. Submission hold points

Do not describe the app as published, Store-certified, production-signed or fully verified on Windows 11 based on these documents. Complete the following against the actual candidate: verified account and product identity; final package and test evidence; WACK review; privacy/UGC review; demo login; accurate screenshots, age rating and commercial metadata. A locally signed test package is not a Microsoft-certified package.

No Partner Center operation, app-name reservation, account creation, agreement acceptance or submission was performed while preparing these documents.
