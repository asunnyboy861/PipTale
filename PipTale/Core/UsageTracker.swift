import Foundation

@MainActor
final class UsageTracker: ObservableObject {
    static let shared = UsageTracker()

    static let freeExportsPerDay = 3
    static let onDeviceDirectorDailyRuns = 20

    private let defaults = UserDefaults.standard

    @Published private(set) var exportsToday: Int = 0
    @Published private(set) var onDeviceRunsToday: Int = 0

    private init() {
        refresh()
    }

    private var dayKey: String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd"
        return formatter.string(from: Date())
    }

    func refresh() {
        exportsToday = defaults.integer(forKey: "exports_\(dayKey)")
        onDeviceRunsToday = defaults.integer(forKey: "ondevice_\(dayKey)")
    }

    var remainingFreeExports: Int {
        max(0, Self.freeExportsPerDay - exportsToday)
    }

    func canExport(isPro: Bool) -> Bool {
        refresh()
        return isPro || exportsToday < Self.freeExportsPerDay
    }

    func recordExport() {
        refresh()
        exportsToday += 1
        defaults.set(exportsToday, forKey: "exports_\(dayKey)")
    }

    func canRunOnDeviceDirector(isPro: Bool) -> Bool {
        refresh()
        return isPro || onDeviceRunsToday < Self.onDeviceDirectorDailyRuns
    }

    func recordOnDeviceDirectorRun() {
        refresh()
        onDeviceRunsToday += 1
        defaults.set(onDeviceRunsToday, forKey: "ondevice_\(dayKey)")
    }
}
