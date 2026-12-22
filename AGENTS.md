# Aite development guidance

- Every new or changed user-facing string must be localized in English and Spanish in `Aite/Localizable.xcstrings` in the same change.
- Keep Spanish translation coverage at 100%. Include button labels, accessibility labels, alerts, empty states, and plural variants. Preserve format placeholders in every translation.
- Use SwiftUI localized string APIs (`Text`, `String(localized:)`, and localized control labels) rather than hard-coded text that bypasses the catalog.
- Before finishing a UI change, open the Spanish catalog in Xcode and confirm every entry is translated. Also compile the catalog with `xcrun xcstringstool compile Aite/Localizable.xcstrings --output-directory /private/tmp/aite-localization-check --language es`.
- Preserve existing uncommitted changes unless the user asks to change them.

## Testing and handoff

- Before presenting app changes, run the unit tests and exercise the affected flow in an iPhone Simulator. Use targeted UI tests where practical and verify the result on screen. Preserve the user's simulator data. Use an isolated test build for fixtures that replace data.
- After testing, attempt to build, install, and launch the latest Aite build on Jose’s paired iPhone. Report whether it launched and any blocker if it did not.
- Finish by launching the current build normally in Simulator, outside the test runner. Bring Simulator to the front, navigate to the changed screen or the starting point of the interaction, and leave it open and ready for hands-on testing.
- Tell the user where to look, what was verified, and what they can try in a short checklist with expected results. Mention any testing or launch failures and distinguish the simulator from the physical phone.

## Domain names

Use the same terms in models, services, view models, views, tests, stored keys, and localized copy. Keep obsolete terms out of the codebase.

- **Saving Item** (concepto de ahorro) is one named monthly contribution. A `SavingItem` has a description and a Monthly Amount (`monthlyAmount`).
- **Monthly Savings** (ahorro mensual) is the sum of all Saving Items’ monthly amounts. **Accrued Savings** is the amount accumulated since the **Savings Start Date** (`savingsStartDate`).
- **Available Savings** (ahorros disponibles) is accrued savings minus the amount of each money goal that is claimed or marked Credit. Deduct each goal once, even when both flags are set.
- A **Goal** (meta) has a **Target** (objetivo). `GoalTarget` stores Money (dinero) or a Timeframe (plazo). `ResolvedGoalTarget` supplies the amount or calendar date for display. `GoalProgressContext` supplies the balance or dates used to calculate progress.
- Use **In Progress**, **Ready**, **Claimed**, and **Completed** for goal status. A regular money goal is Ready at 100%. **Claim** (reclamar) sets `isClaimed`. **Undo Claim** (deshacer reclamo) clears it. Only timeframe goals become Completed.
- **Credit** (crédito) is a property of a money goal, independent of claim status. Multiple Credit goals are allowed. Deduct Credit immediately. Auto-claim pending Credit goals when available savings reach zero or more after deductions. They stay Claimed if savings later fall. Undo Claim also clears Credit.
