import Foundation
import Combine
import UIKit

// MARK: - Models

enum SessionMode: String, Codable {
    case none, work, study
}

struct Shortcut: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var urlString: String
}

struct WeekEntry: Codable {
    var startOfWeek: Date
    var seconds: Int
}

enum StudyStatus: String, CaseIterable, Codable {
    case unseen
    case seen
    case learned
    case tested

    var label: String {
        switch self {
        case .unseen: return "Unseen"
        case .seen: return "Seen"
        case .learned: return "Learned"
        case .tested: return "Tested"
        }
    }

    var icon: String {
        switch self {
        case .unseen: return "circle"
        case .seen: return "sparkles"
        case .learned: return "book"
        case .tested: return "checkmark.seal"
        }
    }

    var progress: Double {
        switch self {
        case .unseen: return 0.0
        case .seen: return 0.33
        case .learned: return 0.66
        case .tested: return 1.0
        }
    }

    var next: StudyStatus {
        switch self {
        case .unseen: return .seen
        case .seen: return .learned
        case .learned: return .tested
        case .tested: return .unseen
        }
    }
}

struct Chapter: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var status: StudyStatus
}

struct Subject: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var title: String
    var notes: String
    var chapters: [Chapter]

    var progress: Double {
        guard !chapters.isEmpty else { return 0 }
        let total = chapters.reduce(0.0) { $0 + $1.status.progress }
        return total / Double(chapters.count)
    }
}

// MARK: - Utilities

extension Calendar {
    func startOfWeek(for date: Date) -> Date {
        let comps = dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return self.date(from: comps) ?? date
    }
}

func formatSeconds(_ s: Int) -> String {
    let hours = s / 3600
    let minutes = (s % 3600) / 60
    let seconds = s % 60
    return String(format: "%02d:%02d:%02d", hours, minutes, seconds)
}

// MARK: - Persistence (UserDefaults based, Codable)

class DataStore {
    static let shared = DataStore()
    private let shortcutsKey = "overlap_shortcuts_v1"
    private let weeksKey = "overlap_weeks_v1"
    private let sessionKey = "overlap_active_session_v1"
    private let subjectsKey = "overlap_subjects_v1"

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()
    private let defaults = UserDefaults.standard
    private let calendar = Calendar.current

    private init() {}

    // Shortcuts
    func loadShortcuts() -> [Shortcut] {
        guard let data = defaults.data(forKey: shortcutsKey),
              let arr = try? decoder.decode([Shortcut].self, from: data) else {
            return [
                Shortcut(title: "Safari", urlString: "https://www.apple.com"),
                Shortcut(title: "Notes", urlString: "mobilenotes://"),
                Shortcut(title: "Mail", urlString: "mailto:")
            ]
        }
        return arr
    }

    func saveShortcuts(_ arr: [Shortcut]) {
        if let data = try? encoder.encode(arr) {
            defaults.set(data, forKey: shortcutsKey)
        }
    }

    // Weekly totals
    func loadWeeks() -> [WeekEntry] {
        guard let data = defaults.data(forKey: weeksKey),
              let arr = try? decoder.decode([WeekEntry].self, from: data) else {
            return []
        }
        return arr
    }

    func saveWeeks(_ arr: [WeekEntry]) {
        if let data = try? encoder.encode(arr) {
            defaults.set(data, forKey: weeksKey)
        }
    }

    func addSeconds(_ seconds: Int, for date: Date) {
        var weeks = loadWeeks()
        let start = calendar.startOfWeek(for: date)
        if let idx = weeks.firstIndex(where: { calendar.isDate($0.startOfWeek, inSameDayAs: start) }) {
            weeks[idx].seconds += seconds
        } else {
            weeks.append(WeekEntry(startOfWeek: start, seconds: seconds))
        }
        saveWeeks(weeks)
    }

    func secondsThisWeek(referenceDate: Date = Date()) -> Int {
        let start = calendar.startOfWeek(for: referenceDate)
        let weeks = loadWeeks()
        if let entry = weeks.first(where: { calendar.isDate($0.startOfWeek, inSameDayAs: start) }) {
            return entry.seconds
        }
        return 0
    }

    // Workspace data
    func loadSubjects() -> [Subject] {
        guard let data = defaults.data(forKey: subjectsKey),
              let arr = try? decoder.decode([Subject].self, from: data) else {
            return [
                Subject(title: "Biology", notes: "Focus on the respiration chapters this week.", chapters: [
                    Chapter(title: "Cells", status: .seen),
                    Chapter(title: "Photosynthesis", status: .learned),
                    Chapter(title: "Genetics", status: .unseen)
                ]),
                Subject(title: "History", notes: "Read the chapter on the industrial revolution.", chapters: [
                    Chapter(title: "Industrial Revolution", status: .tested),
                    Chapter(title: "World War I", status: .seen)
                ])
            ]
        }
        return arr
    }

    func saveSubjects(_ subjects: [Subject]) {
        if let data = try? encoder.encode(subjects) {
            defaults.set(data, forKey: subjectsKey)
        }
    }

    // Active session persisted (so timer survives termination)
    struct PersistedSession: Codable {
        var mode: SessionMode
        var startDate: Date
    }

    func saveActiveSession(mode: SessionMode, startDate: Date) {
        let ps = PersistedSession(mode: mode, startDate: startDate)
        if let data = try? encoder.encode(ps) {
            defaults.set(data, forKey: sessionKey)
        }
    }

    func clearActiveSession() {
        defaults.removeObject(forKey: sessionKey)
    }

    func loadActiveSession() -> PersistedSession? {
        guard let data = defaults.data(forKey: sessionKey),
              let ps = try? decoder.decode(PersistedSession.self, from: data) else {
            return nil
        }
        return ps
    }
}

// MARK: - Session Manager

class SessionManager: ObservableObject {
    @Published var mode: SessionMode = .none
    @Published var startDate: Date? = nil
    @Published private(set) var runningElapsed: TimeInterval = 0

    private var timerCancellable: AnyCancellable?
    private let store = DataStore.shared

    init() {
        if let ps = store.loadActiveSession() {
            self.mode = ps.mode
            self.startDate = ps.startDate
            startTimer()
            updateElapsed()
        }
    }

    func start(_ mode: SessionMode) {
        guard mode != .none else { return }
        self.mode = mode
        self.startDate = Date()
        store.saveActiveSession(mode: mode, startDate: self.startDate!)
        startTimer()
    }

    func stop() {
        guard let started = startDate else { return }
        let duration = Int(Date().timeIntervalSince(started))
        store.addSeconds(duration, for: started)
        store.clearActiveSession()
        self.mode = .none
        self.startDate = nil
        runningElapsed = 0
        stopTimer()
    }

    func elapsedSeconds() -> Int {
        if let start = startDate {
            let accumulated = Int(Date().timeIntervalSince(start))
            return accumulated
        }
        return 0
    }

    func secondsThisWeek() -> Int {
        store.secondsThisWeek()
    }

    private func startTimer() {
        stopTimer()
        timerCancellable = Timer.publish(every: 1.0, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                self?.updateElapsed()
            }
    }

    private func stopTimer() {
        timerCancellable?.cancel()
        timerCancellable = nil
    }

    private func updateElapsed() {
        if let start = startDate {
            runningElapsed = Date().timeIntervalSince(start)
        } else {
            runningElapsed = 0
        }
    }
}
