# Aite development guidance

- Every new or changed user-facing string must be localized in English and Spanish in `Aite/Localizable.xcstrings` in the same change.
- Keep Spanish translation coverage at 100%. Include button labels, accessibility labels, alerts, empty states, and plural variants. Preserve format placeholders in every translation.
- Use SwiftUI localized string APIs (`Text`, `String(localized:)`, and localized control labels) rather than hard-coded text that bypasses the catalog.
- Before finishing a UI change, open the Spanish catalog in Xcode and confirm every entry is translated. Also compile the catalog with `xcrun xcstringstool compile Aite/Localizable.xcstrings --output-directory /private/tmp/aite-localization-check --language es`.
- Preserve existing uncommitted changes unless the user asks to change them.
