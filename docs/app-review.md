# Aite App Review preflight

Internal assessment of dev-icloud. Apple decides approval. Review the [guidelines](https://developer.apple.com/app-store/review/guidelines/), [submission fields](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/) and [privacy definitions](https://developer.apple.com/app-store/app-privacy-details/) again for the actual submission.

## First review · 5903a20 · Hold

| Priority | Evidence and impact | Acceptance test |
| --- | --- | --- |
| High · 1.5 | Settings and Privacy contain no support route. | Open Settings in both languages. Reach a working contact without sharing app data automatically. Verify public support page before release. |
| High · 5.1.1(i) | Policy covers sync and backups but omits retention duration and access to a retained local copy after changing Apple Accounts. | Compare in-app and public policies. Explain local, iCloud and backup deletion, revocation and support disclosures. |
| Medium · 2.3, 3.2.1(viii) | Savings uses the current monthly rate for the entire elapsed interval. Credit can sound like lending. Amounts follow the device region with no exchange conversion. | Explain estimates, deductions, lack of transactions and the single-currency assumption. Verify the warning before enabling sync. |
| Medium · 2.1 | When opening a local store fails, the only action can be enabling iCloud. | Offer a local retry even if sync is disabled. An interrupted transfer must still require the original owner. |
| Release gate · 2.1 | Current signing team cannot provision CloudKit. | Test the signed target on devices and TestFlight. Simulator fixtures cannot establish this. |

## Review route

Use isolated fixtures. Start without a login, try invalid and valid amounts, add a goal, decline sync, check persistence, edit and claim, undo, inspect the garden and guide, then find support and privacy. Test unavailability and cancellation. Repeat in Spanish and check an iPad sheet. Record failures separately from untested cases. Reject crashes, wrong deductions, blocking alerts, unwanted data transfers, broken support links or misleading claims. Retest fixes and request a second independent review.

## Submission checklist

- Validate a clean distribution archive, icon, version, signing, privacy report, deployment target and entitlements. Verify the production CloudKit schema before TestFlight. Test offline edits, account switches, two devices, deletion and restore with disposable records. Never reset production data.
- Supply working public support and privacy URLs and appropriate contact details. Check localized listing, current app screenshots, age rating, content rights, export answers, review contact and privacy questionnaire against the final binary and any support handling. Review the photo attributions and keep license evidence. Do not infer approval or a privacy label from a manifest.
- Suggested reviewer notes follow. Aite is a personal goal planner. It does not connect to banks, transfer money, make loans or offer investments. No login is required. Open Settings, choose an earlier start date and add a monthly saving item. Add a small goal, claim it, inspect the garden and undo the claim. Credit is a planning deduction. Optional private iCloud sync requires an Apple Account in device Settings. Declining sync leaves the planner usable. The water effect can be switched off.
