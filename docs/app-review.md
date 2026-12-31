# Aite App Review preflight

Internal assessment of dev-icloud. Apple decides approval. Review the [guidelines](https://developer.apple.com/app-store/review/guidelines/), [submission fields](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/) and [privacy definitions](https://developer.apple.com/app-store/app-privacy-details/) again for the actual submission.

## First review · 5903a20 · Hold

| Priority | Evidence and impact | Acceptance test |
| --- | --- | --- |
| High · 1.5 | Settings and Privacy contain no support route. | Open Settings in both languages. Reach a working contact without sharing app data automatically. Verify public support page before release. |
| High · 5.1.1(i) | Policy covers sync and backups but omits retention duration and access to a retained local copy after changing Apple Accounts. | Compare in-app and public policies. Explain local, iCloud and backup deletion, revocation and support disclosures. |
| Medium · 2.3, 3.2.1(viii) | Savings uses the current monthly rate for the entire elapsed interval. Credit can sound like lending. Amounts follow the device region with no exchange conversion. | Explain estimates, deductions, lack of transactions and the single-currency assumption. Verify the warning before enabling sync. |
| Medium · 2.1 | When opening a local store fails, the only action can be enabling iCloud. | Offer a local retry even if sync is disabled. An interrupted transfer must still require the original owner. |
| Release gate · 2.1 | CloudKit signing was unavailable during the first review. | Test the signed target on devices and TestFlight. Simulator fixtures cannot establish this. |

## Review route

Use isolated fixtures. Start without a login, try invalid and valid amounts, add a goal, decline sync, check persistence, edit and claim, undo, inspect the garden and guide, then find support and privacy. Test unavailability and cancellation. Repeat in Spanish and check an iPad sheet. Record failures separately from untested cases. Reject crashes, wrong deductions, blocking alerts, unwanted data transfers, broken support links or misleading claims. Retest fixes and request a second independent review.

## Submission checklist

- Validate a clean distribution archive, icon, version, signing, privacy report, deployment target and entitlements. Verify the production CloudKit schema before TestFlight. Test offline edits, account switches, two devices, deletion and restore with disposable records. Never reset production data.
- Supply working public support and privacy URLs and appropriate contact details. Check localized listing, current app screenshots, age rating, content rights, export answers, review contact and privacy questionnaire against the final binary and any support handling. Review the photo attributions and keep license evidence. Do not infer approval or a privacy label from a manifest.
- Suggested reviewer notes follow. Aite is a personal goal planner. It does not connect to banks, transfer money, make loans or offer investments. No login is required. Open Settings, choose an earlier start date and add a monthly saving item. Add a small goal, claim it, inspect the garden and undo the claim. Credit is a planning deduction. Optional private iCloud sync requires an Apple Account in device Settings. Declining sync leaves the planner usable. The water effect can be switched off.

## Reassessment · PR 51

**Internal result** — Approve the tested simulator changes for integration. **Distribution result** — Hold. The evidence below cannot certify live CloudKit or an App Store binary.

| Run | Evidence | Outcome |
| --- | --- | --- |
| Baseline, iPhone 16, iOS 18.3.1 | Unit suite plus settings, decimal and euro entry, claim/undo garden placement, bilingual garden guide, goal creation/relaunch fixture, privacy | 177 passed, zero skipped |
| First adversarial case | Create a $150 Bike goal, choose device storage, try unavailable iCloud in Settings, dismiss warning | Failed. The goal survived but Settings closed unexpectedly. The root and sheet both handled the same alert. |
| Retest | Only the active presentation handles the alert. Test checks the switch stays off, Settings remains open and Bike survives. | Passed. Screenshot inspection also found that the explanation was missing below the rate. |
| Final iPhone focused suite | Grouped footer content, asserted visibility and localized month length in English and Spanish. Verified support label, policy navigation, cancellation, offline decision and Settings round trip alongside the unit suite. | 174 passed, zero skipped |
| iPad Pro 13-inch M4, iPadOS 18.3.1 | Bilingual Settings and policy, declining first sync and unavailable account recovery | 2 passed, zero skipped |
| Final unit rerun | Strengthened malformed snapshot assertion by starting with an unrelated quota error | 171 passed, zero skipped |

Test counts overlap. Relaunch coverage uses an isolated fixture. SwiftData reopen and account ownership use disposable stores with simulated account responses. No real customer records were sent. The iPad mini 27.2 simulator stalled during startup. Interrupted runs are excluded. Repeat on the latest OS before submission. Subsequent signed development builds passed [Mac and physical iPhone checks](macOS.md). Distribution signing and TestFlight checks remain open.

![English Settings](screenshots/review/settings-en.png) ![Spanish Settings](screenshots/review/settings-es.png)

![iPad consent sheet](screenshots/review/ipad-consent.png)

### Review findings resolved

- Added a visible support address, a mail link and a copy action. No message is sent automatically. [Support](support.md) and [privacy](privacy.md) cover both languages. Confirm the support inbox receives mail and honor correspondence deletion requests. No test email was sent.
- Settings describes the estimate, single deduction and absence of financial services. The sync prompt warns about the device currency. New monetary workspaces retain their original currency. Legacy balances without a currency code still need matching device regions. Aite does not convert amounts.
- Settings explains retained local copies. The policy covers local access after account changes, optional sync, deletion and backups. Recovery offers a local retry. Missing, unreadable, oversized and quota failures have distinct guidance. An oversized snapshot still cannot sync until addressed. Never discard its local copy to force recovery.
- Checked both app icons and reviewed attribution metadata for 15 garden photographs against their linked source pages. Keep proof of rights for submitted assets. Attribution review cannot prove ownership of artwork.
- Independent source review accepted these changes for integration subject to simulator checks. Keep the submission checklist above open until a signed release candidate and App Store Connect metadata are available.
