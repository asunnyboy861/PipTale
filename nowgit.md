# Git Repositories

## Main App (iOS Application)
- Repository: https://github.com/asunnyboy861/PipTale
- Clone (SSH): git@github.com:asunnyboy861/PipTale.git
- Branch: main
- Bundle ID: com.zzoutuo.PipTale
- Xcode project: PipTale.xcodeproj (generated from project.yml via xcodegen)

## Policy Pages (Deployed from Main Repository /docs)
- Landing Page: ✅ Active — https://asunnyboy861.github.io/PipTale/
- Support: ✅ Active — https://asunnyboy861.github.io/PipTale/support.html
- Privacy Policy: ✅ Active — https://asunnyboy861.github.io/PipTale/privacy.html
- Terms of Use: ✅ Active — https://asunnyboy861.github.io/PipTale/terms.html
- APP_STORE_ID: placeholder (update once the App Store record exists; landing page download button currently points to a placeholder id)

## Repository Structure
```
PipTale/
├── project.yml                 # xcodegen source of truth
├── PipTale.xcodeproj
├── PipTale/
│   ├── App/                    # entry + root navigation
│   ├── Models/                 # Codable data model
│   ├── Core/                   # pipeline + AI + store
│   ├── Features/               # Home / Director / Studio / Export / Paywall / Settings
│   └── Resources/              # assets, catalogs, privacy manifest, sample clip
├── docs/                       # GitHub Pages (landing, support, privacy, terms)
├── us.md / price.md / capabilities.md / app_review_info.md
└── .gitignore                  # excludes secrets, keytext, audit reports
```

## Confidential (never committed)
- `keytext.md`, `keytext_inventory.md` (ASO strategy)
- `app_audit.md` (release audit)
- `GLMProxySecret.txt` (local dev key, excluded from Release builds)
- `.env`
