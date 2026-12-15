# Aite development guidance

- Every new or changed user-facing string must be localized in English and Spanish in `Aite/Localizable.xcstrings` in the same change.
- Keep Spanish translation coverage at 100%. Include button labels, accessibility labels, alerts, empty states, and plural variants. Preserve format placeholders in every translation.
- Use SwiftUI localized string APIs (`Text`, `String(localized:)`, and localized control labels) rather than hard-coded text that bypasses the catalog.
- Before finishing a UI change, open the Spanish catalog in Xcode and confirm every entry is translated. Also compile the catalog with `xcrun xcstringstool compile Aite/Localizable.xcstrings --output-directory /private/tmp/aite-localization-check --language es`.
- Preserve existing uncommitted changes unless the user asks to change them.

## Domain names

- **SavingItem** is one named monthly contribution. `monthlySavings` is the sum of all Saving Items per month.
- **Savings** starts at `savingsStartDate`. `availableSavings` is accrued monthly savings minus redeemed money goals and all Credit goals.
- **Goal** has a stored `GoalTarget`: a money amount or a timeframe. `ResolvedGoalTarget` is the amount or calendar date derived for display. `GoalProgressContext` supplies the current savings amount or dates used to calculate progress.
- **Credit** is a money Goal with `isCredit == true`. Multiple Credit goals are allowed. Each Credit amount reduces `availableSavings` immediately and Credit goals cannot be redeemed.
- Use these names consistently in models, services, view models, views, tests, storage, and localized UI. Keep obsolete terminology out of the codebase.
