# Pricing Configuration

## Monetization Model: Subscription (IAP) / Freemium with IAP

PipTale is free to download with a fully usable Free tier (local rendering, 720p exports with watermark, 3 exports per day). Pro subscriptions unlock unlimited 1080p exports, no watermark, all caption styles and templates, batch variants and BYO AI models. A non-consumable Studio Lifetime buyout covers local + BYO usage forever (no hosted Cloud Director). A Team subscription covers teams.

## Subscription Group
- **Group Name**: PipTale Pro
- **Reference Name**: PipTale Pro
- **Products in group**: `com.zzoutuo.PipTale.pro.monthly`, `com.zzoutuo.PipTale.pro.yearly`, `com.zzoutuo.PipTale.team.monthly`

## Subscription Tiers (Auto-Renewable)

### 1. Monthly Subscription
- **Reference Name**: PipTale Pro Monthly
- **Product ID**: `com.zzoutuo.PipTale.pro.monthly`
- **Type**: Auto-renewable subscription
- **Price**: $9.99 USD per month
- **Display Name**: `PipTale Pro Monthly` (19 chars, ≤35 ✅)
- **Description**: `Unlimited 1080p reels, no watermark, all styles` (52 chars, ≤55 ✅)
- **Localization**: English (US)
- **Subscription Group**: PipTale Pro
- **Restore Purchases**: ✅ Required

### 2. Yearly Subscription
- **Reference Name**: PipTale Pro Yearly
- **Product ID**: `com.zzoutuo.PipTale.pro.yearly`
- **Type**: Auto-renewable subscription
- **Price**: $49.99 USD per year (58% savings vs monthly)
- **Display Name**: `PipTale Pro Yearly` (18 chars, ≤35 ✅)
- **Description**: `A full year of unlimited 1080p reels and cloud hooks` (55 chars, ≤55 ✅)
- **Localization**: English (US)
- **Subscription Group**: PipTale Pro (same group as monthly)
- **Restore Purchases**: ✅ Required

### 3. Team Subscription
- **Reference Name**: PipTale Team Monthly
- **Product ID**: `com.zzoutuo.PipTale.team.monthly`
- **Type**: Auto-renewable subscription
- **Price**: $19.99 USD per month
- **Display Name**: `PipTale Team Monthly` (20 chars, ≤35 ✅)
- **Description**: `One bill for your app team, with Cloud Director` (50 chars, ≤55 ✅)
- **Localization**: English (US)
- **Subscription Group**: PipTale Pro (same group as monthly)
- **Restore Purchases**: ✅ Required
- **Note**: Team unlocks the same Pro feature set as the Pro plans plus Cloud Director, sold as a team license for small app teams; seat enforcement is honor-based in v1 (no per-seat provisioning).

## One-Time Purchases (Non-Consumable)

### 1. Studio Lifetime
- **Reference Name**: PipTale Studio Lifetime
- **Product ID**: `com.zzoutuo.PipTale.studio.lifetime`
- **Type**: Non-consumable (one-time purchase, permanently unlocked)
- **Price**: $99.99 USD (one-time)
- **Display Name**: `PipTale Studio Lifetime` (23 chars, ≤35 ✅)
- **Description**: `Own local rendering and your own AI models forever` (51 chars, ≤55 ✅)
- **Localization**: English (US)
- **Restore Purchases**: ✅ Required
- **Note**: No ongoing hosted costs — includes all local features plus BYO AI models; hosted Cloud Director is NOT included (UI states this explicitly).

## Free Tier (Default)

- **Price**: Free
- **Features**:
  - Local rendering with unlimited projects
  - Compact 720p exports with a small watermark
  - 3 exports per day
  - 2 caption styles (Clean, Bold) and 2 templates (Clean, Bold)
  - Smart templates and on-device AI hooks (20 a day where Apple Intelligence is available)
- **Conversion hooks**:
  - Export sheet: "Remove watermark with Pro" and locked 1080p / App Store Preview presets
  - Locked caption styles (Pop, Karaoke) and templates (Meme, Minimal)
  - "More hooks with Pro" under hook cards
  - Studio "Variants" button locks for free users
  - Daily limit message after 3 free exports

## Pro Features Unlocked (All Paid Tiers)

| Feature | Free | Pro (All Paid Tiers) |
|---------|:----:|:--------------------:|
| Local rendering and projects | Unlimited | Unlimited 1080p / no watermark |
| Export presets | Compact 720p | 1080×1920 + 886×1920 App Store Preview |
| Exports per day | 3 | Unlimited |
| Caption styles | Clean, Bold | All (Clean, Bold, Pop, Karaoke) |
| Templates | Clean, Bold | All (Clean, Bold, Meme, Minimal) |
| Batch variants | ❌ | ✅ up to 12 per run |
| On-device AI hooks | 20 a day | Unlimited |
| Hosted Cloud Director (GLM) | ❌ | ✅ Subscriptions only — ❌ Not included in Studio Lifetime (BYO instead) |
| Bring your own AI model (BYO) | ❌ | ✅ Unlimited (Pro, Yearly, Team, Studio Lifetime) |
| Presenter PiP, captions, tap zoom | ✅ | ✅ |

## Free Trial
- **Duration**: 7 days
- **Type**: Free trial (auto-converts to paid subscription)
- **Available for**: Pro Monthly and Pro Yearly (configured as Introductory Offer in App Store Connect)

## Policy Pages Required
- Support Page: ✅ (includes subscription management + cancellation instructions)
- Privacy Policy: ✅
- Terms of Use (EULA): ✅
- **Total policy pages**: 3

## Apple IAP Compliance Checklist
- [x] Auto-renewal terms will be included in Terms of Use
- [x] Cancellation instructions will be included in Support Page
- [x] Pricing clearly stated in PaywallView
- [x] Free trial terms included (if applicable)
- [x] Restore purchases functionality implemented
- [x] No external payment links (Guideline 3.1.1)
- [x] No price references to outside-App-Store options
- [x] All IAP descriptions ≤ 55 characters
- [x] All IAP display names ≤ 35 characters
