# Aite on iPhone and Mac

## Running the development builds

Open Aite.xcodeproj. Use scheme Aite on iPhone or AiteMac on My Mac (macOS 26 or later). Both targets build the Aite module and use the same signed identifier and private container. The shared source files keep SwiftData model identities, validation, calculations, claim handling, sequences and sync consistent. AppKit and UIKit differences stay in the app. CanopyKit owns plant assignment, growth, rendering and the guide.

On Mac, use Command-N for a goal, Command-I for the garden guide, and Command-comma for Settings. Edit a goal from the row or press Return on a selection. Allocate after sets a sequence. Drag to reorder in Custom with the filter off. Use the contextual menu to delete a goal or Saving Item. Settings contains Savings, sync and effects, and the privacy policy. Water motion uses device sensors only on supported mobile hardware.

## Sync behavior

Sync starts off on a new installation. Turn it on independently on each device using the same Apple Account. Check the account and local content before accepting a merge. Deletions travel to the other device. Turning sync off retains local data. Preferences stay local.

New monetary workspaces store their original currency code in the local SwiftData journal and the encrypted payload. The destination formats that currency with its own locale. Aite never converts money. Legacy balances without a code still rely on the device locale. Keep their regions consistent. Sync pauses if tagged balances meet incompatible or untagged money. A draft opened under a different currency must be reopened.

CKSyncEngine schedules uploads and receives changes. On foreground activation the app verifies the owner, reads the current record and rechecks the owner before accepting a newer revision. This covers a missed push or a change feed that has not caught up. The Mac also refreshes after wake. Pending edits remain durable. No instantaneous delivery guarantee applies.

When an Aite window is visible, including Settings, the Mac coalesces private database pushes into a direct read after one second. A push during a read gets a follow-up check. If a notification is delayed, the Mac checks the known record after six seconds, doubling the interval after idle checks up to five minutes. After a new revision, the Mac checks every six seconds for the first minute before backing off. Unchanged reads do not extend that minute. These are scheduling targets, not delivery deadlines. A hidden or disconnected workspace stops these extra checks. CKSyncEngine continues to handle normal synchronization. These checks do not finish a picker draft or restart paused sync.

## Continuous sync and refresh

With iCloud enabled, Aite queues each committed change and requests a prompt send. CloudKit still schedules background work. Uploads and reads in progress can be shared by concurrent callers. If a send advances the accepted revision and leaves edits pending, Aite requests one more send after verifying the owner again. Unresolved errors and throttling still pause sync. The direct record read verifies ownership before and after the request. A stale missing-record response cannot override a newer accepted revision.

- On iPhone and iPad, pull down from the top of Goals. A stationary hold in Custom still starts a reorder.
- On Mac, choose View → Refresh or press Command-R from the main window or Settings.
- In Settings, Sync Now runs the same operation. The time shown is the latest verified sync during this connection. Queued local work takes precedence over that time. An offline or paused device cannot retrieve changes the other device has yet to upload.

The Savings Start Date picker persists a local draft immediately in the account's SwiftData journal. It applies the date after one second without edits, on dismissal, on backgrounding, on manual refresh, or with a concurrent committed change. Reopening an interrupted session recovers the draft. A newer accepted remote date takes precedence over an uncommitted local draft. Until the draft is applied the picker can show a different date from the committed balance. A pause beyond one second counts as a committed selection and can allocate reserved amounts automatically.

A development test with two independent stores on the Mac measured 2.29 seconds from the first of two rapid picker changes to server acknowledgment, including the one-second delay, and 0.20 seconds for the other session to read that date on demand. These single-run measurements do not predict background push latency.

## Repeatable checks

- Run the Aite unit and UI tests in Simulator with isolated fixtures. Run `swift test` in Packages/CanopyKit.
- Launch the Mac Debug app with `-isolatedUI -testGardenPaging -AppleLanguages (es) -AppleLocale es_ES` as separate arguments. The debug fixture uses an in-memory store and separate preferences. Check plot two, open the guide, then remove goal 11. The remaining guide should report ten plants.
- Run `python3 scripts/verify-development-pair.py /path/to/mac/Aite.app /path/to/iphone/Aite.app` on signed development products. This reads build configuration and privacy declarations. It cannot establish App Store privacy eligibility or validate live sync.
- Use separate development test data for live checks. Never reset a shared environment. Check local creation, a remote edit, offline claims on the same goal, reconnect, deletion, and a repeat launch. Verify a single deduction and matching IDs, status and amounts. Test Apple Account changes only with designated test accounts.

## Development validation · 30 December 2026

- Signed Mac and physical iPhone builds launched. The development product checks passed. The Mac Release configuration built with signing disabled.
- The simulator regression selection passed 182 tests including 175 app unit tests, privacy, currency entry, settings, garden placement and the bilingual guide. All 49 CanopyKit tests passed. The Spanish app catalog compiled with 129 translated entries.
- Mac interaction checks covered keyboard entry, invalid amounts, saving locally, the monthly total, Spanish goal status, a two-plot garden and guide selection after deletion.
- Temporary development clients used in-memory stores and unique private CloudKit zones. The physical iPhone fetched a Mac goal, deleted it, created its own goal and added a monthly Saving Item. A fresh Mac client verified the result, currency and deletion marker. The final run used automatic CKSyncEngine sends on each platform. The disposable zones were removed and the regular iPhone build was reinstalled and launched.
- Two live Mac sessions reproduced a stale foreground read after successful uploads. With the direct record check, both reached revision 3 with equal data and no pending edits.
- These checks do not establish background push latency, physical Apple Account switching, production schema readiness or App Review approval. The normal Mac installation was left opted out for hands-on testing.
