import SwiftUI
import UIKit

struct ContentView: View {
    @EnvironmentObject var session: SessionManager
    @EnvironmentObject var shortcutsVM: ShortcutsViewModel
    @EnvironmentObject var workspaceVM: WorkspaceViewModel
    @State private var showingSetup = false
    @State private var showingAddSubject = false
    @State private var showingAddChapter = false
    @State private var newSubjectTitle = ""
    @State private var newChapterTitle = ""
    @State private var activeSubjectID: UUID?

    var body: some View {
        NavigationStack {
            TabView {
                focusTab
                    .tabItem {
                        Label("Focus", systemImage: "timer")
                    }

                workspaceTab
                    .tabItem {
                        Label("Workspace", systemImage: "deskclock")
                    }

                growthTab
                    .tabItem {
                        Label("Growth", systemImage: "tree")
                    }
            }
            .navigationTitle("Calm Study")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: { showingSetup = true }) {
                        Image(systemName: "gearshape")
                    }
                }
            }
            .sheet(isPresented: $showingSetup) {
                SettingsView()
                    .environmentObject(shortcutsVM)
            }
            .sheet(isPresented: $showingAddSubject) {
                NavigationStack {
                    Form {
                        Section(header: Text("New subject")) {
                            TextField("Subject name", text: $newSubjectTitle)
                        }
                    }
                    .navigationTitle("Add subject")
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Cancel") {
                                showingAddSubject = false
                                newSubjectTitle = ""
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Save") {
                                workspaceVM.addSubject(title: newSubjectTitle)
                                showingAddSubject = false
                                newSubjectTitle = ""
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $showingAddChapter) {
                NavigationStack {
                    Form {
                        Section(header: Text("New chapter")) {
                            TextField("Chapter title", text: $newChapterTitle)
                        }
                    }
                    .navigationTitle("Add chapter")
                    .toolbar {
                        ToolbarItem(placement: .topBarLeading) {
                            Button("Cancel") {
                                showingAddChapter = false
                                newChapterTitle = ""
                                activeSubjectID = nil
                            }
                        }
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Save") {
                                if let subjectID = activeSubjectID {
                                    workspaceVM.addChapter(to: subjectID, title: newChapterTitle)
                                }
                                showingAddChapter = false
                                newChapterTitle = ""
                                activeSubjectID = nil
                            }
                        }
                    }
                }
            }
        }
    }

    private var focusTab: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Quiet focus")
                        .font(.title2.weight(.semibold))
                    Text("Start a calm work or study session, then let the app keep the rhythm gentle.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)

                    if session.mode == .none {
                        VStack(spacing: 12) {
                            HStack(spacing: 12) {
                                ChoiceButton(title: "Work", accent: .blue) {
                                    session.start(.work)
                                }
                                ChoiceButton(title: "Study", accent: .green) {
                                    session.start(.study)
                                }
                            }
                        }
                    } else {
                        VStack(spacing: 12) {
                            HStack {
                                VStack(alignment: .leading) {
                                    Text(session.mode == .work ? "Working" : "Studying")
                                        .font(.headline)
                                    Text(formatSeconds(Int(session.runningElapsed)))
                                        .font(.system(size: 42, weight: .semibold, design: .monospaced))
                                }
                                Spacer()
                                Button(action: { session.stop() }) {
                                    Image(systemName: "pause.circle.fill")
                                        .font(.title)
                                        .foregroundColor(.red)
                                }
                            }

                            HStack(spacing: 10) {
                                ForEach(shortcutsVM.shortcuts) { shortcut in
                                    ShortcutButton(shortcut: shortcut)
                                }
                            }
                        }
                    }
                }
                .padding(22)
                .background(
                    LinearGradient(colors: [Color.mint.opacity(0.16), Color.blue.opacity(0.10)], startPoint: .topLeading, endPoint: .bottomTrailing)
                )
                .cornerRadius(28)
                .shadow(color: .black.opacity(0.06), radius: 12, x: 0, y: 8)

                VStack(alignment: .leading, spacing: 12) {
                    Text("This week")
                        .font(.subheadline.weight(.semibold))
                    HStack {
                        Text(formatSeconds(shortcutsVM.secondsThisWeek()))
                            .font(.title2.weight(.semibold))
                        Spacer()
                        Text("of calm effort")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(18)
                .background(Color.white.opacity(0.85))
                .cornerRadius(24)
                .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
            }
            .padding()
        }
    }

    private var workspaceTab: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your desk")
                            .font(.title2.weight(.semibold))
                        Text("Add subjects, break them into chapters, and mark each step as seen, learned, or tested.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(action: { showingAddSubject = true }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title2)
                    }
                }

                ForEach(workspaceVM.subjects) { subject in
                    SubjectCard(subject: subject, onAddChapter: { subjectID in
                        activeSubjectID = subjectID
                        showingAddChapter = true
                    }, onToggleChapter: { chapterID in
                        workspaceVM.toggleStatus(for: chapterID, in: subject.id)
                    })
                }

                if workspaceVM.subjects.isEmpty {
                    Text("Add your first subject to start building your calm study map.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color.white.opacity(0.75))
                        .cornerRadius(18)
                }
            }
            .padding()
        }
    }

    private var growthTab: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Growing reward")
                        .font(.title2.weight(.semibold))
                    Text("Your tree grows as you make steady progress through your subjects.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }

                ZStack {
                    RoundedRectangle(cornerRadius: 30)
                        .fill(Color.white.opacity(0.9))
                        .frame(height: 280)
                        .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 6)

                    VStack(spacing: 18) {
                        RewardTreeView(progress: workspaceVM.overallProgress())
                        ProgressView(value: workspaceVM.overallProgress(), total: 1.0)
                            .tint(.green)
                        Text("\(Int(workspaceVM.overallProgress() * 100))% complete")
                            .font(.title3.weight(.semibold))
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("How it works")
                        .font(.headline)
                    Text("Seen = a first step, learned = deeper understanding, tested = completed mastery. The tree reflects the average of your whole workspace.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(18)
                .background(Color.white.opacity(0.85))
                .cornerRadius(24)
            }
            .padding()
        }
    }
}

struct ChoiceButton: View {
    let title: String
    let accent: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity)
                .padding()
                .background(accent.opacity(0.85))
                .foregroundColor(.white)
                .cornerRadius(16)
        }
    }
}

struct SubjectCard: View {
    let subject: Subject
    let onAddChapter: (UUID) -> Void
    let onToggleChapter: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(subject.title)
                        .font(.headline)
                    Text(subject.notes.isEmpty ? "Write a small note about this subject" : subject.notes)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
                Text("\(Int(subject.progress * 100))%")
                    .font(.subheadline.weight(.semibold))
                    .foregroundColor(.green)
            }

            ProgressView(value: subject.progress, total: 1.0)
                .tint(.green)

            VStack(spacing: 8) {
                ForEach(subject.chapters) { chapter in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(chapter.title)
                                .font(.subheadline)
                            Text(chapter.status.label)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Button(action: { onToggleChapter(chapter.id) }) {
                            HStack(spacing: 4) {
                                Image(systemName: chapter.status.icon)
                                Text(chapter.status.label)
                            }
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.mint.opacity(0.18))
                            .foregroundColor(.primary)
                            .clipShape(Capsule())
                        }
                    }
                    .padding(10)
                    .background(Color.white.opacity(0.8))
                    .cornerRadius(14)
                }
            }

            Button(action: { onAddChapter(subject.id) }) {
                Label("Add chapter", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(Color(.systemGray6))
                    .cornerRadius(14)
            }
        }
        .padding(16)
        .background(Color.white.opacity(0.85))
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.04), radius: 8, x: 0, y: 4)
    }
}

struct RewardTreeView: View {
    let progress: Double

    var body: some View {
        let leafCount = Int(max(0, min(12, progress * 12)))

        return ZStack {
            Circle()
                .fill(Color.green.opacity(0.12))
                .frame(width: 210, height: 210)

            ForEach(0..<leafCount, id: \.self) { index in
                Circle()
                    .fill(Color.green.opacity(0.85))
                    .frame(width: 18, height: 18)
                    .position(x: 110 + CGFloat(index % 3) * 20, y: 95 + CGFloat(index / 3) * -20)
            }

            Capsule()
                .fill(Color.brown.opacity(0.85))
                .frame(width: 22, height: 90)
                .offset(y: 30)

            Capsule()
                .fill(Color.brown.opacity(0.75))
                .frame(width: 16, height: 60)
                .rotationEffect(.degrees(-35))
                .offset(x: -18, y: -5)

            Capsule()
                .fill(Color.brown.opacity(0.75))
                .frame(width: 16, height: 60)
                .rotationEffect(.degrees(35))
                .offset(x: 18, y: -5)
        }
        .frame(height: 180)
    }
}

struct SettingsView: View {
    @EnvironmentObject var shortcutsVM: ShortcutsViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var localShortcuts: [Shortcut] = []

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Shortcuts")) {
                    ForEach($localShortcuts) { $shortcut in
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("Title", text: $shortcut.title)
                            TextField("URL", text: $shortcut.urlString)
                        }
                        .padding(.vertical, 4)
                    }

                    Button(action: {
                        localShortcuts.append(Shortcut(title: "New shortcut", urlString: "https://"))
                    }) {
                        Label("Add shortcut", systemImage: "plus")
                    }
                }
            }
            .navigationTitle("Shortcuts")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") {
                        shortcutsVM.shortcuts = localShortcuts
                        shortcutsVM.save()
                        dismiss()
                    }
                }
            }
            .onAppear {
                localShortcuts = shortcutsVM.shortcuts
            }
        }
    }
}

struct ShortcutButton: View {
    var shortcut: Shortcut

    var body: some View {
        Button(action: { openShortcut(shortcut) }) {
            VStack(spacing: 6) {
                Image(systemName: shortcut.urlString.isEmpty ? "sparkles" : "square.grid.2x2")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .padding(8)
                    .background(Color(.systemGray6))
                    .cornerRadius(10)
                Text(shortcut.title)
                    .font(.caption)
                    .lineLimit(1)
            }
            .frame(width: 88, height: 84)
            .background(Color(white: 0.98))
            .cornerRadius(16)
            .shadow(color: .black.opacity(0.04), radius: 4, x: 0, y: 2)
        }
    }

    private func openShortcut(_ sc: Shortcut) {
        guard !sc.urlString.isEmpty, let url = URL(string: sc.urlString) else { return }
        UIApplication.shared.open(url, options: [:], completionHandler: nil)
    }
}
