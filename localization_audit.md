# Localization Audit — PipTale

## Scope
- UI strings extracted from Swift sources via `SWIFT_EMIT_LOC_STRINGS=YES` (.stringsdata): 230 user-facing keys.
- Catalog: `PipTale/Resources/Localizable.xcstrings` (source language en) + `PipTale/Resources/InfoPlist.xcstrings` (photo permission text).
- Languages shipped: en (source), zh-Hans, fr, de, es, pt-BR, ja, ko.
- Compiled output verified: `PipTale.app` contains de/en/es/fr/ja/ko/pt-BR/zh-Hans `.lproj`.
- Runtime verified with `-AppleLanguages "(de)"` and `"(zh-Hans)"` screenshots — no English leftovers, no truncation.

## Categories audited
| Category | Status | Notes |
|---|---|---|
| SwiftUI view literals (`Text`, `Button`, `Label`, `TextField`, `Toggle`, navigation titles) | Done | All literals are `LocalizedStringKey`; variables use `String(localized:)` |
| Enum display names (`Plan`, `CaptionStyle`, `BYOProviderKind`, `ContactSupportView.Subject`) | Done | `String(localized:)` or brand names intentionally untranslated (`PipTale`, `GLM (Z.ai / BigModel)`) |
| Error / alert messages (`DirectorError`, `ReelRenderError`, `RecordingImportError`) | Done | `String(localized:)` + `LocalizedError` |
| Info.plist permission text (`NSPhotoLibraryAddUsageDescription`) | Done | `InfoPlist.xcstrings` with 7 translations |
| App Store metadata | Done | `keytext.md` (en-US); ASC localized metadata to be filled by `ios-asc-metadata-pricing` |
| Rendered video content (`AI-generated` label, watermark, sample script) | Intentionally English (content language) | US-market promo content; presenter/voice language follows script text |
| Non-localizable dynamic data (project names, prices, variant IDs, model names) | N/A | Formatted with system APIs / `Product.displayPrice` |

## Rules applied
- No string concatenation for user-facing text; placeholders use interpolation (`%lld`, `%@`).
- Count strings use "Label: value" structure (`Exports left today: %lld`) to avoid plural rules.
- Currency/price uses StoreKit `displayPrice` and `priceFormatStyle` with static fallback only when the store is unavailable.
- CJK scripts get CJK speech voices and chunked timing estimates.

## Verification red lines
- [x] 0 untranslated `Text(variable)` calls in user-facing views
- [x] All 9 `.lproj` present in built app
- [x] de / zh-Hans launch screenshots show native UI only
- [x] No English-only fallback strings in alerts or errors
