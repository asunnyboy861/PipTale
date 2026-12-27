import Foundation

enum ExportValidator {
    static func validate(duration: Double, preset: ExportPreset) -> [ExportIssue] {
        var issues: [ExportIssue] = []
        if preset.name == "appStorePreview" {
            if duration < 15 {
                issues.append(ExportIssue(message: String(localized: "App Store Preview must be at least 15 seconds."), autoFixable: false))
            }
            if duration > 30 {
                issues.append(ExportIssue(message: String(localized: "Trimmed to 30 seconds to meet App Store Preview rules."), autoFixable: true))
            }
        }
        if duration > preset.maxDuration {
            issues.append(ExportIssue(message: String(localized: "Trimmed to fit the preset duration limit."), autoFixable: true))
        }
        return issues
    }

    static func effectiveDuration(timelineDuration: Double, preset: ExportPreset) -> Double {
        min(timelineDuration, preset.maxDuration)
    }
}
