# Aite private sync · AIT-06

The integration branch is dev-icloud. Real CloudKit validation and production promotion require an Apple Developer team with iCloud and Push Notifications. A Personal Team cannot complete these gates. No production schema or release has been deployed.

See [Mac and iPhone validation](macOS.md) for native targets, currency behavior and development test results.

## Architecture

AiteSession uses Observation. A single main-actor SwiftData context per active account commits typed goal and Saving Item rows, configuration, CanopyKit state and sync metadata together. Synchronous editor saves report errors before dismissing. No view owns the database or triggers a claim by rendering. The previous defaults-based services are available only in Debug for historical tests and UI fixtures. There is no import from pre-release defaults.

SwiftData automatic mirroring is explicitly disabled. CKSyncEngine uses the private database of iCloud.mx.andar.Aite. Zone Aite contains one AiteState record named state with an encrypted binary payload. The payload format and local schema are versioned separately. Treat production changes as additive. A failed or incompatible decode must never be interpreted as an empty account.

The pending delta is the difference between typed local data and the accepted revision, plus retired IDs, financial generations and per-claim dependencies. A stored in-flight revision and rotating write receipts handle missed acknowledgments. Local and remote changes to unrelated fields can coexist. The accepted value wins conflicting edits. Deletion defeats stale edits. A stale claim cannot revive a retired target generation. Two offline devices can claim different goals against the same funds and leave a negative balance. One goal UUID is deducted once.

The accepted garden history takes precedence on incompatible branches. CanopyKit reconciles the surviving goals, so a newly created offline preview can change after sync. Verify reversals, plot paging and the guide. The wire payload has a conservative 900,000-byte guard. Retired identities grow over time. Oversized changes remain local and sync pauses. Measure long-lived accounts before release and introduce a new wire version if chunking or compaction becomes necessary.

## Local review on a Personal Team

Run `scripts/build-local-review.sh` from a clean commit. It exports HEAD to a temporary directory, uses Xcode automatic provisioning and builds a separate Debug app named Aite Local with bundle ID mx.andar.Aite.LocalReview. It never installs or launches the app. The same app data flows through SwiftData without any cloud transport. This is not a cloud synchronization test. Do not distribute this build as Aite.

## Required release checks

1. Build the normal Aite scheme with the eligible team. Inspect the signed application for the intended container, CloudKit service, push entitlement and remote-notification mode. Confirm the entitlement environment agrees with the build.
2. Use two isolated devices and synthetic financial data in the development environment. Begin with no data, create goals and a linked sequence on one installation, then restore the other. Verify exact amounts, reservations, Credit, estimated dates, plant identity and guide. Confirm a clock update alone does not trigger a new write.
3. Take both devices offline. Exercise independent claims, duplicate claims, Undo, retargeting, deletion, simultaneous reordering, an open editor and competing start dates. Reconnect in both orders. Confirm eventual convergence and no double deduction. Repeat after killing the app between local save, send, server acceptance and local acknowledgment.
4. Test account sign-out, a switch while suspended, denied access, quota exhaustion, unverified ownership and recovery. Confirm account stores never mix. Local edits persist. A failed identity check can temporarily hide an account store and expose a separate local workspace. Confirm the consent prompt before combining previously unbound data. Verify decline and interruption. No implicit import across accounts.
5. Delete and reinstall only isolated test builds after confirmed delivery. Check missing zone, missing record, malformed data and future format behavior. Confirm synchronization pauses without replacing good data. Test notification delivery, long offline periods, payload limits and the cost of large sessions on a physical device.
6. Run the full Aite test plan, CanopyKit tests, Spanish catalog compilation, iPhone and iPad visual checks and Release archive verification. Review real device evidence before promoting the development schema through CloudKit Console. Verify production using isolated TestFlight accounts. Development records never move with the schema.

## PR review practice

Each phase targets dev-icloud. Compare the proposed head to that branch, trace every writer, require failing examples for suspected defects, add focused regressions and re-review the actual fix. Carry forward previous failure cases. Keep live-service gates separate from simulator coverage. A passing local run cannot establish that Apple provisioned a container or delivered a push.
