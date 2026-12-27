import Foundation

enum SettingsKeys {
    static let cloudDirector = "cloud_director_enabled"
    static let includeAILabel = "export_ai_label"
    static let writeVariantID = "export_variant_filename"
    static let saveToPhotos = "export_save_to_photos"
}

enum CloudDirectorSettings {
    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: SettingsKeys.cloudDirector)
    }
}
