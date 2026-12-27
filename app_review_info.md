# App Review Information

## Demo Account for Apple Review

- **Login required**: No. PipTale has no account system.
- **How to test the full flow offline**: Launch the app → tap **Try the sample**. The bundled sample recording is analyzed on device, three hooks are written, a presenter and captions are rendered, and the Studio preview plays. Tap **Export** → choose **Compact 720p** → **Export** to produce an MP4 (free plan: 720p with a small watermark, 3 exports per day).
- **Importing your own recording**: Tap **Pick from Photos** or **Browse Files** and select any portrait screen recording (MP4/MOV).

### API Key Configuration
- No API key is required. Free users get smart templates plus on-device Apple Intelligence hooks where available.
- Optional: **Settings → Your own AI models → Add your own model** lets a reviewer connect a compatible AI endpoint (base URL, model name, API key stored in the iOS Keychain). This is optional and not needed to review the app.
- Optional (subscription plans): **Settings → Cloud Director** sends only text app details to our proxy to write hooks.

### Subscription Testing
- Subscription group: **PipTale Pro**
  - `com.zzoutuo.PipTale.pro.monthly` — $9.99/month, 7-day free trial
  - `com.zzoutuo.PipTale.pro.yearly` — $49.99/year, 7-day free trial
  - `com.zzoutuo.PipTale.team.monthly` — $19.99/month
- Non-consumable: `com.zzoutuo.PipTale.studio.lifetime` — $99.99 one-time (local features + BYO AI models; hosted Cloud Director is not included and the paywall states this).
- **Restore Purchases** is available on the paywall and in Settings.

### Required Links (In-App)
- Privacy Policy: https://asunnyboy861.github.io/PipTale/privacy.html
- Terms of Use: https://asunnyboy861.github.io/PipTale/terms.html
- Support: https://asunnyboy861.github.io/PipTale/support.html
- Manage Subscription: https://apps.apple.com/account/subscriptions

## Review Notes

### AI Features
PipTale uses AI to help write short-video scripts (hooks, lines, call to action).
1. **On-device (default, free)**: Apple Foundation Models are used where Apple Intelligence is available (iOS 26+). If unavailable, the app falls back to built-in smart templates. No network request is needed.
2. **Your own AI model (optional, paid)**: Users may configure their own compatible AI provider (base URL, model name, API key). Keys are stored in the iOS Keychain and requests go directly to the endpoint the user configured.
3. **Cloud Director (optional, subscription plans)**: Off by default. When turned on in Settings, the app sends only text (app name, one-line pitch, feature facts) plus an anonymous device identifier and a signed App Store transaction receipt to our proxy for entitlement checks and hook generation. No recordings or videos are uploaded.

All AI-generated content is a script suggestion; the user chooses the hook and reviews it before export. Exported videos include an **AI-generated** label by default (toggle in Settings → Export). The AI feature is not required to use the core editing and export flow.

### Subscription Functionality
The paywall displays all plans with prices, billing periods, the 7-day free trial terms for Pro plans, an auto-renewal disclosure, links to the Privacy Policy and Terms of Use, and Restore Purchases. Subscriptions can be managed or canceled from Settings → Manage Subscription.

### China App Store Compliance
This app does NOT include ChatGPT functionality or reference ChatGPT in any user-facing UI or metadata for the China storefront. The AI features use Apple's on-device models plus a generic "Bring Your Own AI Model" option where users configure their own endpoint. No specific AI provider is promoted or bundled in the UI. App facts are only sent to the cloud when the user explicitly enables Cloud Director on a subscription plan.

### Content and Generation
Videos are created from the user's own screen recordings. The app does not host, share, or transmit user media, and it includes no social or UGC community features. Age rating: 4+.
