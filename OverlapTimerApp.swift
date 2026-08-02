import SwiftUI

@main
struct OverlapTimerApp: App {
    @StateObject private var session = SessionManager()
    @StateObject private var shortcutsVM: ShortcutsViewModel
    @StateObject private var workspaceVM: WorkspaceViewModel

    init() {
        let shortcuts = DataStore.shared.loadShortcuts()
        let subjects = DataStore.shared.loadSubjects()
        _shortcutsVM = StateObject(wrappedValue: ShortcutsViewModel(initial: shortcuts))
        _workspaceVM = StateObject(wrappedValue: WorkspaceViewModel(initial: subjects))
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(session)
                .environmentObject(shortcutsVM)
                .environmentObject(workspaceVM)
        }
    }
}

final class ShortcutsViewModel: ObservableObject {
    @Published var shortcuts: [Shortcut]

    init(initial: [Shortcut]) {
        self.shortcuts = initial
    }

    func save() {
        DataStore.shared.saveShortcuts(shortcuts)
    }

    func secondsThisWeek() -> Int {
        DataStore.shared.secondsThisWeek()
    }
}

final class WorkspaceViewModel: ObservableObject {
    @Published var subjects: [Subject]

    init(initial: [Subject]) {
        self.subjects = initial
    }

    func save() {
        DataStore.shared.saveSubjects(subjects)
    }

    func addSubject(title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        subjects.append(Subject(title: trimmed, notes: "", chapters: []))
        save()
    }

    func addChapter(to subjectID: UUID, title: String) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = subjects.firstIndex(where: { $0.id == subjectID }) else { return }

        subjects[index].chapters.append(Chapter(title: trimmed, status: .unseen))
        save()
    }

    func toggleStatus(for chapterID: UUID, in subjectID: UUID) {
        guard let subjectIndex = subjects.firstIndex(where: { $0.id == subjectID }),
              let chapterIndex = subjects[subjectIndex].chapters.firstIndex(where: { $0.id == chapterID }) else { return }

        subjects[subjectIndex].chapters[chapterIndex].status = subjects[subjectIndex].chapters[chapterIndex].status.next
        save()
    }

    func overallProgress() -> Double {
        guard !subjects.isEmpty else { return 0 }
        let average = subjects.reduce(0.0) { partial, subject in
            partial + subject.progress
        } / Double(subjects.count)
        return average
    }
}
