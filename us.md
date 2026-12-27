# PipTale - iOS Development Guide

## Executive Summary

PipTale turns a raw iPhone screen recording into a finished, presenter-led short video. Drop a recording, and PipTale detects the on-screen taps, zooms into the action, writes three scroll-stopping hooks, voices the script, places an animated presenter in a picture-in-picture bubble, renders word-by-word captions, stamps an AI-generated label, and exports a TikTok-ready 1080×1920 MP4 or an App Store Preview 886×1920 MP4 — fully on device.

- **Target audience**: US indie iOS developers and small app teams who need installs, hate being on camera, and have no time to edit.
- **Platform**: iPhone and iPad, iOS 17.0+ (Apple Foundation Models used when iOS 26+ is available).
- **Naming / Bundle ID**: App name `PipTale`. The Chinese guide suggested a macOS-first product with `app.piptale.*` product IDs; per skill standard the iOS Bundle ID is `${BUNDLE_PREFIX}PipTale` = `com.zzoutuo.PipTale` and IAP product IDs use the same prefix (`com.zzoutuo.PipTale.*`). This override is intentional and carried through all phases.
- **Key differentiators**: one-drop reel pipeline, no credits ("No credits. Ever."), local rendering, BYO multi-provider AI (no single hardcoded model), Studio Lifetime buyout, hosted GLM Cloud Director for subscribers only.

## Competitive Analysis

| App | Strengths | Weaknesses | Our Advantage |
|-----|-----------|------------|---------------|
| HeyGen | Large avatar library, multilingual | Credit pricing, no screen-recording editing, cloud-only | Records → directs → renders → exports in one app; no credits; local |
| Creatify | URL-to-ad, fast | Avatar mispronounces words, must regenerate, credit model | Real screen recording is the hero; presenter is PiP; on-device rendering |
| Screen Studio | Polished recording look | No AI script, no presenter, no batch, subscription only | Hooks + voice + presenter + batch variants + Lifetime buyout |
| RocketSim / Matte | Simulator recording tools | Recording only, no AI directing | Automatic tap detection, zoom, ripples, script and captions |
| CapCut / Captions | Strong caption editor | Manual timeline editing, no screen-tap awareness | Zero timeline: Drop → Pick → Export |

## Feature Inventory

### Primary Features

| # | Feature | User Operation Flow | Data Input | Processing | Data Output | Persistence | Acceptance Criteria |
|---|---------|--------------------|------------|------------|-------------|-------------|---------------------|
| 1 | Sample reel | 1. Open app → 2. Tap "Try the sample" → 3. Analysis overlay → 4. Director opens with hooks | Bundled `sample_demo.mp4`, sample app facts | Probe → CV motion analysis → scene graph → template hooks | Director screen with taps, duration, 3 hooks | `Projects/<uuid>/project.json`, `index.json` | Within 15 s on device: 3 hooks, ≥1 detected tap, project persisted |
| 2 | Import recording | 1. Tap "Pick from Photos" or "Browse Files" → 2. Choose MP4/MOV → 3. Analysis → Director | User video (Photos / Files) | Copy into project dir → probe (size, fps, duration, audio) → motion analysis | Director with real tap count and hooks | Recording + project JSON | Any portrait/landscape MP4/MOV imports; unreadable file shows friendly alert |
| 3 | Tap & scene analysis | Automatic after import | Recording file | 4 fps grayscale frame diff (36×78): centroid + confidence for taps; energy thresholds for idle/action/transition | `EventTrack` + `SceneGraph` | Project JSON | Sample yields 11 taps and 19 scene segments; no-tap recordings fall back to trim mode with notice |
| 4 | Hook direction | 1. Director → 2. View 3 hook cards → 3. Optional "Regenerate hooks" | App name, one-line pitch, facts | Router: BYO (Pro) → GLM hosted (subscription) → Apple Foundation Models (iOS 26+, 20/day free) → TemplateDirector (20 hooks) | 3 `ReelScript`s with provider badge + fallback note | Project JSON | Always returns 3 scripts; fallback note explains any downgrade |
| 5 | Voice synthesis | Automatic when entering Studio | Selected script text | AVSpeechSynthesizer writes PCM to CAF cache; word timings estimated by weight; silent fallback if synth fails | `AudioSegment[]` with words | Audio cache + sidecar JSON | Segments have non-zero duration; captions advance word by word |
| 6 | Timeline build | Automatic | Project + script + audio segments | Trim/expand clips around taps to narration length; zoom keys (1.35×) + ripples at taps; PiP rect; captions; overlays | `Timeline` | Project JSON (`renderedTimeline`) | Timeline duration = narration + tail; clips cover full duration |
| 7 | Studio preview | 1. Tap "Make it" → 2. Preview renders and loops → 3. Tweak inspector | Timeline edits | 540×960 preview render via same compositor as export | Looping MP4 preview | `preview.mp4` | Preview ready < 15 s for 12 s sample; edits re-render after debounce |
| 8 | Inspector tweaks | Toggle presenter, choose corner, size slider, caption style, voice rate | UI controls | Rebuild timeline + debounced preview re-render | Live updated preview | Project JSON | Every control persists and changes preview |
| 9 | Export | 1. Studio → Export → 2. Pick preset → 3. Export → 4. Share / Save to Photos / Copy caption | Preset, AI-label toggle | Full-resolution AVAssetWriter render with mixed voice audio | MP4 in `exports/`, variant ID, caption | `exports/<ID>.mp4`, variant list | Output has video + audio track; duration matches timeline; free tier watermark + 720p |
| 10 | Presets & validation | Automatic in export sheet | Estimated duration | ExportValidator: App Store Preview 15–30 s (auto-trim >30 s, blocks <15 s); TikTok 1080×1920 | Inline issues + button state | — | Preview <15 s blocks export; >30 s shows trim note |
| 11 | Batch variants | 1. Studio → Variants (Pro) → 2. Choose hooks + caption styles → 3. Start | Hook × style selection (≤12) | Sequential renders with variant IDs `PT-YYYYMMDD-A1` | Variant files + ShareLinks | Project `exports` | Up to 12 variants produced; progress updates |
| 12 | Paywall & IAP | 1. Tap Free badge / locked feature → 2. Pick plan → 3. Purchase / Restore | Product selection | StoreKit 2: monthly/yearly subscriptions (7-day trial), Studio Lifetime, Team monthly | Reactive plan state, unlocked features | StoreKit entitlements + Keychain | Plan state updates immediately after purchase; Restore works; legal links present |
| 13 | BYO AI models | 1. Settings → Your own AI models → 2. Add model → 3. Fill provider/base URL/model/key → 4. Test → 5. Save | Provider config + API key | Keychain storage; chat-completion adapters (OpenAI-compatible, Anthropic, Gemini); Test Connection | Saved provider used by router when Pro | UserDefaults configs + Keychain keys | Key never in UserDefaults; Test shows success/failure; router uses provider when enabled |
| 14 | Cloud Director (GLM) | Settings toggle (subscription only) | Opt-in | `GLMDirector` posts facts to shared Worker proxy with StoreKit JWS or dev key; 401/429 mapped to friendly notes with fallback | Sharper hooks | — | Without entitlement falls back to Apple/template with note |
| 15 | Contact Support | 1. Settings → Contact Support → 2. Pick subject tile → 3. Fill name/email/message → 4. Submit | 7 subject tiles + 3 required fields | POST `/api/feedback` with `app_name=PipTale` | Success alert / friendly error | — | Validation gating; success clears form |
| 16 | Settings | Plan, AI, export toggles, cache clear, support, legal, version | User prefs | `@AppStorage` + Keychain + StoreKit | Persisted settings | UserDefaults / Keychain | Version read from bundle dynamically |
| 17 | Project library | Home lists recent reels, context menu delete | Saved projects | Index load/save, cascade delete of directory | List rows with taps/duration/exports | `index.json` | Relaunch restores projects |
| 18 | Multi-language | Automatic by system language | — | String Catalog with 8 languages (en source, zh-Hans, fr, de, es, pt-BR, ja, ko) + InfoPlist.xcstrings | Localized UI | `Localizable.xcstrings` | All 9 lproj compiled; no hardcoded UI strings |

### Sub-Features & Detail Interactions

| # | Parent | Sub-Feature | Detail | Interaction |
|---|--------|-------------|--------|-------------|
| 1.1 | Director | Voice preview | Speaks the hook using AVSpeechSynthesizer | Tap speaker icon on hook card; tap again to stop |
| 1.2 | Director | App details | Edit app name, pitch, facts then "Update hooks" | DisclosureGroup form |
| 1.3 | Director | Provider badge | Template / On-device / Cloud per script | Capsule badge |
| 1.4 | Studio | Presenter corner | 4-corner picker + size slider | Buttons + slider |
| 1.5 | Studio | Caption styles | Clean, Bold free; Pop, Karaoke Pro | 2×2 grid chips with lock icons |
| 1.6 | Export | Save to Photos | Add-only Photos permission | Button with result notice |
| 1.7 | Export | Copy caption | Caption + hashtags to clipboard | Button with copied state |
| 1.8 | Settings | Cloud Director toggle | Only for subscription plans | Locked row opens paywall |
| 1.9 | Settings | Clear cache | Clears voice/preview cache, keeps projects | Button + confirmation text |
| 1.10 | Support | Subject tiles | 2-column grid, "Other" full width with custom field | Tile buttons with checkmark state |

### Cross-Feature Dependencies

| Dependency | Source | Target | Data Passed | Trigger |
|------------|--------|--------|-------------|---------|
| Analysis → Director | Home/Import | DirectorView | Project with EventTrack + SceneGraph | Analysis complete |
| Director → Studio | DirectorView | StudioView | selectedScriptIndex | "Make it" |
| StoreKit → Router | PurchaseManager | ModelRouter | plan / canUseHostedGLM / canUseBYO | Every script generation |
| Voice cache → Renderer | VoiceEngine | ReelRenderer | AudioSegment files + word timings | Timeline build |
| Render → Library | ExportSheet | AppState.projects | Variant + output file | Export completes |

## Apple Design Guidelines Compliance

- **HIG**: native NavigationStack, SF Symbols, system fonts, dynamic light/dark colors, 44pt hit targets, safe areas, haptics-free calm animations, VoiceOver labels + accessibility identifiers on main controls.
- **App Review 3.1.1/3.1.2**: StoreKit 2 only; paywall shows price, period, 7-day trial terms, auto-renew disclosure, Privacy Policy + Terms links and Restore Purchases.
- **2.1(a) App completeness**: Free tier works end to end without login or key; sample reel requires zero setup.
- **AI disclosure**: AI-generated label on by default; video overlays carry the label.
- **Privacy**: no tracking, no data collection; recordings stay in the app sandbox; cloud director is opt-in and sends only text facts; BYO keys in Keychain.
- **China compliance**: no vendor brand names in user-facing strings or metadata; generic "your own AI model" wording.

## Technical Architecture

- **Language**: Swift 5.9 (Swift 6 ready), SwiftUI, StoreKit 2, AVFoundation, CoreImage/CoreGraphics, Vision not required (CV frame diff used), PhotosUI, Photos.
- **Architecture**: MVVM with `@MainActor` ObservableObjects; pure-function pipeline layers (`VideoMotionAnalyzer`, `SceneAnalyzer`, `TimelineBuilder`, `FrameComposer`, `ReelRenderer`).
- **Data**: JSON files under `Documents/PipTale/` (index + project packages), audio cache CAFs, UserDefaults for prefs, Keychain for BYO keys and GLM user id.
- **Networking**: URLSession for GLM proxy (subscription JWS) and BYO providers (direct to user endpoint).

## Module Structure

```
PipTale/
├── App/PipTaleApp.swift, RootView.swift
├── Models/Models.swift
├── Core/
│   ├── AppState.swift, AppPaths.swift, AppLinks.swift, AppSettings.swift
│   ├── Theme.swift, KeychainHelper.swift
│   ├── PurchaseManager.swift, UsageTracker.swift
│   ├── RecordingImporter.swift, VideoMotionAnalyzer.swift, SceneAnalyzer.swift
│   ├── VoiceEngine.swift, TimelineBuilder.swift, FrameComposer.swift, ReelRenderer.swift
│   ├── ExportValidator.swift, ReelPipeline.swift, SelfTestRunner.swift
│   └── AI/DirectorProtocol.swift, TemplateDirector.swift, AppleFoundationDirector.swift,
│       BYOProviders.swift, GLMDirector.swift, ModelRouter.swift
├── Features/Home, Director, Studio, Export, Paywall, Settings
└── Resources/Assets.xcassets, Localizable.xcstrings, InfoPlist.xcstrings, PrivacyInfo.xcprivacy, sample_demo.mp4
```

## Data Flow Diagram

```
Feature: One-Drop Reel
┌──────────────────────────────────────────────────────────────┐
│ Input: sample_demo.mp4 / PhotosPicker / fileImporter          │
│   └── RecordingImporter.copyIntoProject + probe               │
│        │                                                      │
│ Analysis: VideoMotionAnalyzer (4fps frame diff)               │
│   └── Movie samples → taps(centroid, conf) + SceneAnalyzer    │
│        │ EventTrack + SceneGraph                              │
│ Storage: AppState.mutate → index.json + project.json          │
│   └── Route .director(id)                                     │
│ Direction: ModelRouter → BYO / GLM / AppleFM / Template       │
│   └── 3 ReelScripts → project.json                            │
│ Studio: VoiceEngine (CAF + word timings) → TimelineBuilder   │
│   └── Timeline → ReelRenderer (AVAssetWriter, 540×960 preview)│
│ Export: ReelRenderer (720p/1080p/886×1920) + mixAudio         │
│   └── exports/PT-YYYYMMDD-A1.mp4 → Variant → Photos/Share     │
└──────────────────────────────────────────────────────────────┘
```

## Implementation Flow

1. Project config via xcodegen (iOS 17, iPhone+iPad, 9 known regions).
2. Models + persistence + theme.
3. Import + CV analysis + scene graph.
4. AI layer (template, Apple FM, GLM proxy, BYO) + router.
5. Voice engine + timeline builder + frame composer + renderer.
6. Views: Home, Director, Studio, Export, Paywall, Settings, BYO, Support.
7. Localization catalogs (8 languages + InfoPlist).
8. Self-test harness + simulator verification.

## UI/UX Design Specifications

- **Colors**: Ink `#0B0F14`, Paper `#F6F7F9`, Pip Teal `#14C8B8`, Pip Amber `#FFB020`, Success `#22C55E`, Danger `#EF4444`; adaptive light/dark.
- **Typography**: SF Pro rounded — Display 28 bold, Section 20 semibold, Headline 15 semibold, Body 14, Caption 12.
- **Layout**: 20pt horizontal padding, 16pt card radius, 12pt control radius, capsule primary buttons.
- **Motion**: 0.15–0.2 s ease-out on press; no confetti; calm progress overlays.

## Code Generation Rules

- One feature per file, MVVM, no third-party UI libraries, no ffmpeg.
- All user-visible text via `LocalizedStringKey` / `String(localized:)`.
- No hardcoded version strings, no `try!` / `fatalError`, no `print`/`NSLog` in production paths.
- Fallbacks at every pipeline stage; never dead-end the user.

## Build & Deployment Checklist

- [x] `xcodegen generate` + knownRegions patch
- [x] Simulator build (iPhone 18 Pro + iPad Pro) green
- [x] Self-test end-to-end on simulator (sample → render with audio)
- [x] Localization compiled (9 lproj)
- [ ] Archive/upload via App Store Connect (manual / ios-appstore-upload)
