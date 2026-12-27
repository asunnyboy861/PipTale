# PipTale — 配置文档

> 本文档同时作为 PHASE 2 能力登记与 PHASE 8.5 配置清单。核心流程（示例短片 / 导入录屏 → 分析 → 钩子 → 配音 → 预览 → 导出）零配置即可使用；下列为需要 App Store Connect / Apple 门户操作或可选增强项。

## 一、⚠️ 手动配置（增强功能 — 不配置不影响基本使用）

### 🔵 IAP StoreKit 配置（App Store Connect → 你的 App → 订阅 / App 内购买项目）
在 App Store Connect 创建以下产品（ID 与代码 `PurchaseManager.ProductID` 完全一致）：

| 产品 ID | 类型 | 价格 | 说明 |
|---|---|---|---|
| `com.zzoutuo.PipTale.pro.monthly` | 自动续订订阅 | $9.99 / 月 | 订阅组 `PipTale Pro`；配置 7 天免费试用（Introductory Offer） |
| `com.zzoutuo.PipTale.pro.yearly` | 自动续订订阅 | $49.99 / 年 | 同一订阅组 `PipTale Pro`；7 天免费试用 |
| `com.zzoutuo.PipTale.team.monthly` | 自动续订订阅 | $19.99 / 月 | 同一订阅组 `PipTale Pro`；团队授权 |
| `com.zzoutuo.PipTale.studio.lifetime` | 非消耗型 | $99.99 一次买断 | 本地功能 + BYO，不含托管 Cloud Director |

- 订阅组名称 / 参考名称：`PipTale Pro`；各产品显示名与描述见 `price.md`（均 ≤35 / ≤55 字符）。
- 沙盒测试：Xcode → Settings → Accounts 添加沙盒账号，或使用 StoreKit Testing 本地配置（模拟器无商品时付费墙会显示静态参考价并提示稍后再试，不会崩溃）。
- App Store Server Notifications V2：可指向 `https://cramjam-api.calcs.top/storekit/webhook`（与 GLM Worker 共用域名；不配置不影响客户端权益）。

### 🟢 App Store Connect 审核信息配置
- 审核备注与演示指引：复制 `app_review_info.md` 的 `## Review Notes` 到 ASC「App 审核信息 → 备注」。
- 无需演示账号（无登录体系）；审核员点 `Try the sample` 即可离线走通完整流程。
- 出口合规：`ITSAppUsesNonExemptEncryption = false` 已写入 Info.plist，上传时选择「否」。

### 🟡 GLM 云导演（订阅档可选增强）
- 白名单已自动注册并生效：`appId = piptale`，`bundleId = com.zzoutuo.PipTale`（Worker `cramjam-api.calcs.top`）。
- 生产通道：StoreKit 2 `jwsRepresentation`（自动续订 / 非消耗型均可验签），客户端已实现备用线路 fallback 与 401/429 友好降级。
- 本地调试用 devKey：出于安全策略**未**把 `~/.local/share/glm_secrets/glm_dev_key` 写入工程（`GLMProxySecret.txt` 已加入 `.gitignore`，Release 配置通过 `EXCLUDED_SOURCE_FILE_NAMES` 排除）。如需本地联调，请在 `PipTale/GLMProxySecret.txt` 手动放入 devKey（不入库），端到端验证后删除。
- 对应商品类型：自动续订（月/年/Team）、非消耗型（Studio Lifetime，Worker 支持但本 App 产品文案明确 Lifetime 不含托管 Cloud Director，界面只对订阅档开放开关）。

### ✍️ 签名与归档
- `project.yml` 已写入 `DEVELOPMENT_TEAM: JP4TN5PTS3`（项目级，所有 target 继承），模拟器构建通过。
- 归档前在 Xcode → Settings → Accounts 登录开发者账号；如提示需要更新描述文件，执行：
  `xcodebuild -project PipTale.xcodeproj -scheme PipTale -destination 'generic/platform=iOS' -allowProvisioningUpdates build`

### 🖼 其他商店资料（由 ios-asc-metadata-pricing / ios-appstore-upload 完成）
- App Store 名称 / 副标题 / 关键词 / 描述 / What's New / 审核备注：见 `keytext.md`（已通过 16 项校验）。
- 政策链接（已部署 GitHub Pages）：隐私政策、使用条款、支持页。
- App 隐私答案：`Data Not Collected`（无追踪、无采集，见 `PrivacyInfo.xcprivacy`）。
- App 图标：`PipTale/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png`（1024×1024，Agnes 生成）。

## 二、✅ 自动配置记录（已由系统完成，无需操作）

### Capabilities 自动配置
- Xcode 工程 `PipTale.xcodeproj`（xcodegen 生成，`project.yml` 为唯一真实来源）：iOS 17.0+，iPhone + iPad（`TARGETED_DEVICE_FAMILY 1,2`），Bundle ID `com.zzoutuo.PipTale`。
- 本地化：`knownRegions` 含 en / Base / zh-Hans / fr / de / es / pt-BR / ja / ko；构建产物含 9 个 `.lproj`。
- 隐私清单 `PipTale/Resources/PrivacyInfo.xcprivacy`：不追踪、不采集；声明 UserDefaults（CA92.1）、文件时间戳（C617.1）、磁盘空间（E174.1）。
- Info.plist：`ITSAppUsesNonExemptEncryption=false`、`NSPhotoLibraryAddUsageDescription`（已本地化到 8 语言）、`NSAppTransportSecurity.NSAllowsArbitraryLoads=false`（仅 HTTPS）。
- 本地化资源：`Localizable.xcstrings`（230 键 × 8 语言）、`InfoPlist.xcstrings`。
- 示例素材：`PipTale/Resources/sample_demo.mp4`（由脚本生成的 12.6s 真实 UI 演示录屏，用于零素材体验）。
- 图标与吉祥物：`AppIcon`（1024）、`PipMascot`（内置讲解员形象）、`AccentColor`（Pip Teal）。

### 后端服务
- 联系客服：`POST https://msg.calcs.top/api/feedback`（字段 name / email / subject / message / app_name=PipTale，全部必填；已验证可用）。
- GLM 代理：`https://cramjam-api.calcs.top`（备用 `https://cramjam-proxy.iocompile67692.workers.dev`）。
- 政策页面：GitHub Pages `/docs`（见 `nowgit.md`）。

### 代码生成
- 完整 One-Drop Reel 管线：导入 → CV 运动分析（帧差/质心/置信度）→ 场景图 → 钩子路由（BYO → GLM → Apple FM → 模板）→ 语音合成（AVSpeechSynthesizer + 词级时间戳）→ 时间线（点击放大 1.35× / 涟漪 / PiP / 字幕 / 叠加层）→ AVAssetWriter 逐帧渲染（视频 + 混音 AAC 音频）。
- 免费限制：720p + 水印 + 3 次/天导出 + 2 字幕样式 + 2 模板 + 端侧 AI 20 次/天（软降级模板）；Pro/Yearly/Team/Studio Lifetime 解锁逻辑见 `PurchaseManager`。

### 💡 使用提示（非开发者配置，App 内操作即可）
- 免费用户导出在 Export Sheet 选择 `Compact 720p`；Pro 解锁 1080p 与 App Store Preview。
- 设置 → Your own AI models 可添加自带模型（Keychain 存储，支持自定义 Base URL 与模型名）。
- 设置 → Cloud Director 仅订阅档显示；默认关闭（隐私优先）。

### 部署
- GitHub 仓库与 GitHub Pages：见 `nowgit.md`。

## 三、能力检测详情

### Analysis
- 检测到的能力需求：Photos 写入（保存导出到相册）、出站 HTTPS 网络（GLM / BYO / 客服反馈 / StoreKit）。
- 未使用：iCloud/CloudKit、推送通知、后台模式、HealthKit、WeatherKit、Watch、App Groups、麦克风/相机、位置、广告。

### No Configuration Needed
- 无需登录 / 账号体系；无需第三方 SDK；无需服务器部署（复用共享 GLM Worker）；无需麦克风/相机权限（从相册或文件导入录屏）。

### Verification
- 构建：iPhone 18 Pro 模拟器 `** BUILD SUCCEEDED **`；iPad Pro 13-inch (M5) 模拟器构建通过（见 PHASE 6 记录）。
- 自测（DEBUG，`PIPTALE_SELFTEST=1`）：示例短片分析 11 个点击 / 19 个场景段；生成 3 个钩子；5 段语音含词级时间戳；时间线 11.99s；渲染 540×960 输出含 1 视频轨 + 1 音频轨，时长 11.99s；渲染耗时约 8.3s（模拟器）。
- 多语言：de / zh-Hans 真机模拟器启动截图验证，无英文残留、无截断。
- GLM 白名单：`register_app.sh list` 已包含 `piptale / com.zzoutuo.PipTale`。
