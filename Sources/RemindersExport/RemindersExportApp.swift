import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ExportCore

@main @MainActor struct RemindersExportApp: App {
    @StateObject private var updates = UpdateController()
    var body: some Scene {
        WindowGroup("Reminders Export") {
            ContentView().environmentObject(updates)
                .task { updates.startIfConfigured() }
                .frame(minWidth: 790, minHeight: 540)
        }
        .defaultSize(width: 940, height: 640)
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") { updates.checkForUpdates() }
                    .disabled(!updates.configured || !updates.canCheckForUpdates || updates.exportInProgress)
                Toggle("Automatically check for updates", isOn: Binding(get: { updates.automaticChecks }, set: { updates.setAutomaticChecks($0) }))
                    .disabled(!updates.configured)
                Toggle("Download updates in background", isOn: Binding(get: { updates.automaticDownloads }, set: { updates.setAutomaticDownloads($0) }))
                    .disabled(!updates.configured || !updates.automaticChecks)
            }
        }
    }
}

@MainActor struct ContentView: View {
    @StateObject private var store = ReminderStore()
    @EnvironmentObject private var updates: UpdateController
    @State private var inspector: ReminderRecord?
    @State private var savedURL: URL?
    @State private var exporting = false
    var body: some View {
        Group {
            switch store.phase {
            case .idle: welcome
            case .loading: VStack(spacing: 14) { ProgressView(); Text("Reading your reminder lists…").foregroundStyle(.secondary) }.frame(maxWidth: .infinity, maxHeight: .infinity)
            case .denied: accessDenied
            case .failed(let reason): errorView(reason)
            case .ready: workspace
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            if let version = updates.readyVersion {
                HStack(spacing: 10) {
                    Image(systemName: "arrow.down.circle.fill").foregroundStyle(Color.accentColor)
                    Text("Version \(version) is ready").font(.subheadline.weight(.semibold))
                    Spacer()
                    Button("Restart & Update") { updates.restartAndUpdate() }
                        .buttonStyle(.borderedProminent).disabled(exporting)
                }
                .padding(.horizontal, 16).padding(.vertical, 10)
                .background(.regularMaterial)
                Divider()
            }
        }
        .onChange(of: exporting) { _, value in updates.exportInProgress = value }
        .task { await store.startIfAuthorized() }
        .alert("Export failed", isPresented: Binding(get: { store.exportError != nil }, set: { if !$0 { store.exportError = nil } })) {
            Button("OK", role: .cancel) { store.exportError = nil }
        } message: { Text(store.exportError ?? "") }
        .sheet(item: $inspector) { reminder in detail(reminder) }
    }
    private var welcome: some View {
        VStack(spacing: 18) {
            Image(systemName: "checklist.checked").font(.system(size: 66, weight: .light)).foregroundStyle(Color.accentColor)
            Text("Take your reminders with you.").font(.largeTitle.bold())
            Text("Export all lists or just the reminders you select.\nEverything stays on this Mac until you choose a file destination.")
                .font(.body).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Connect to Reminders") { Task { await store.authorizeAndLoad() } }
                .buttonStyle(.borderedProminent).controlSize(.large)
            Label("Read-only app • No accounts or analytics", systemImage: "lock.shield").font(.caption).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(40)
    }
    private var accessDenied: some View {
        VStack(spacing: 15) {
            Image(systemName: "lock.circle").font(.system(size: 48)).foregroundStyle(.secondary)
            Text("Reminders access is off").font(.title2.bold())
            Text("In System Settings, open Privacy & Security → Reminders and enable Reminders Export.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            HStack {
                Button("Open Settings") { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/System Settings.app")) }
                Button("Try again") { Task { await store.authorizeAndLoad() } }.buttonStyle(.borderedProminent)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(40)
    }
    private func errorView(_ reason: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "exclamationmark.triangle").font(.system(size: 42)).foregroundStyle(.orange)
            Text("Could not load reminders").font(.title2.bold())
            Text(reason).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Retry") { Task { await store.authorizeAndLoad() } }.buttonStyle(.borderedProminent)
        }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(40)
    }
    private var workspace: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HSplitView {
                sidebar.frame(minWidth: 230, idealWidth: 255, maxWidth: 340)
                reminderPane.frame(minWidth: 470)
            }
            Divider()
            footer
        }
    }
    private var header: some View {
        HStack(spacing: 12) {
            Image(systemName: "tray.and.arrow.down.fill").font(.title2).foregroundStyle(Color.accentColor)
            Text("Reminders Export").font(.title2.bold())
            Spacer()
            Label("Local only", systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary).help("Your reminders stay on this Mac. Only the update checker connects to GitHub.")
            Button { Task { await store.load() } } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                .disabled(exporting)
        }.padding(16)
    }
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Lists").font(.headline)
                Spacer()
                Text(store.listSelection.count == store.lists.count ? "\(store.listSelection.count) selected" : "\(store.listSelection.count) of \(store.lists.count)")
                    .font(.caption).monospacedDigit().foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                MixedCheckbox(state: store.listState, enabled: !store.lists.isEmpty, label: "All lists") { store.toggleAllLists() }
                Text("All lists").fontWeight(.medium)
                Spacer()
            }.padding(.vertical, 4)
            Button { store.focus(nil) } label: {
                Label("All selected lists", systemImage: "list.bullet")
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(store.focusedListID == nil ? Color.accentColor.opacity(0.15) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
            }.buttonStyle(.plain)
            Divider()
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(store.accounts) { account in
                        HStack(spacing: 8) {
                            MixedCheckbox(state: store.accountState(account), enabled: true, label: "Select lists in \(account.title)") { store.toggleAccount(account) }
                            Text(account.title).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                            Spacer()
                        }.padding(.top, 8).padding(.bottom, 3)
                        ForEach(account.lists) { list in
                            HStack(spacing: 6) {
                                Toggle(isOn: Binding(get: { store.listSelection.contains(list.id) }, set: { store.toggleList(list.id, on: $0) })) {
                                    EmptyView()
                                }.labelsHidden().toggleStyle(.checkbox)
                                    .accessibilityLabel("Export \(list.title)")
                                Button { store.focus(list.id) } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: "list.bullet.circle.fill")
                                            .font(.title3)
                                            .foregroundStyle(store.colors[list.id] ?? Color.accentColor)
                                            .accessibilityHidden(true)
                                        Text(list.title).lineLimit(1)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.vertical, 7).padding(.horizontal, 5)
                                    .contentShape(Rectangle())
                                    .background(store.focusedListID == list.id ? Color.accentColor.opacity(0.15) : Color.clear, in: RoundedRectangle(cornerRadius: 6))
                                }.buttonStyle(.plain).help("Preview \(list.title)")
                            }.padding(.leading, 7)
                        }
                    }
                }
            }
            Label("Grouped by account", systemImage: "info.circle")
                .font(.caption2).foregroundStyle(.secondary)
                .help("Apple provides list titles and colors, but not custom list icons or Reminders folders.")
        }.padding(14).background(.regularMaterial)
    }
    private var reminderPane: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(store.paneTitle).font(.headline).lineLimit(1)
                    Text(store.scopedCountLabel).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer()
                Toggle("Include completed", isOn: $store.includeCompleted).toggleStyle(.checkbox)
            }.padding(15)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search titles, notes, URLs", text: $store.search).textFieldStyle(.plain)
                if !store.search.isEmpty { Button { store.search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain).accessibilityLabel("Clear search") }
            }.padding(9).background(.quaternary, in: RoundedRectangle(cornerRadius: 8)).padding(.horizontal, 15)
            HStack(spacing: 8) {
                MixedCheckbox(state: store.visibleState, enabled: store.scopeSelected && !store.visible.isEmpty, label: "Select visible reminders") {
                    store.allVisible(store.visibleState.nextIsSelected)
                }
                Text("Select visible").font(.subheadline)
                Spacer()
                Picker("Sort by", selection: $store.sort) {
                    ForEach(ReminderSort.allCases) { sort in Text(sort.label).tag(sort) }
                }.frame(maxWidth: 180)
                Button { store.ascending.toggle() } label: {
                    Image(systemName: store.ascending ? "arrow.up" : "arrow.down")
                }
                .help(store.ascending ? "Ascending; click for descending" : "Descending; click for ascending")
                .accessibilityLabel(store.ascending ? "Ascending order" : "Descending order")
            }.padding(15)
            if !store.scopeSelected && store.focusedListID != nil {
                Label("Check this list in the sidebar to select reminders for export.", systemImage: "info.circle")
                    .font(.caption).foregroundStyle(.secondary).padding(.horizontal, 15).padding(.bottom, 10)
            } else if !store.search.isEmpty {
                Text("Search only filters the preview; select visible affects matching reminders.")
                    .font(.caption2).foregroundStyle(.secondary).padding(.horizontal, 15).padding(.bottom, 10)
            }
            Divider()
            if store.visible.isEmpty {
                VStack(spacing: 12) { Image(systemName: "list.bullet.rectangle").font(.largeTitle).foregroundStyle(.secondary); Text(store.focusedListID == nil && store.listSelection.isEmpty ? "Choose a list" : "No matching reminders").foregroundStyle(.secondary) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView { LazyVStack(spacing: 0) { ForEach(store.visible) { r in reminderRow(r) } } }
            }
        }
    }
    private func reminderRow(_ r: ReminderRecord) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Toggle(isOn: Binding(get: { store.scopeSelected && store.itemSelection.contains(r.id) }, set: { store.toggleReminder(r.id, on: $0) })) { EmptyView() }
                .labelsHidden().toggleStyle(.checkbox).disabled(!store.scopeSelected)
                .accessibilityLabel("Export \(r.title)")
            // This is a read-only status, not a second selection control.
            Image(systemName: r.completed ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(Color.secondary.opacity(0.55))
                .accessibilityLabel(r.completed ? "Completed, read only" : "Incomplete, read only")
                .help(r.completed ? "Completed (read only)" : "Incomplete (read only)")
                .padding(.top, 2)
            VStack(alignment: .leading, spacing: 5) {
                Text(r.title.isEmpty ? "Untitled" : r.title)
                    .fontWeight(.medium).fixedSize(horizontal: false, vertical: true)
                Text(store.listName(r.listID)).font(.caption).foregroundStyle(.secondary)
                if let notes = r.notes, !notes.isEmpty {
                    Text(notes).font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let url = r.url, !url.isEmpty {
                    Label { Text(url).textSelection(.enabled).fixedSize(horizontal: false, vertical: true) } icon: { Image(systemName: "link") }
                        .font(.caption).foregroundStyle(.secondary)
                }
                if !metadata(r).isEmpty {
                    Text(metadata(r).joined(separator: "  ·  "))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            Button { inspector = r } label: { Image(systemName: "info.circle") }.buttonStyle(.borderless)
                .accessibilityLabel("Show reminder details")
        }.padding(.horizontal, 15).padding(.vertical, 9)
        .overlay(alignment: .bottom) { Divider().padding(.leading, 15) }
    }
    private func metadata(_ r: ReminderRecord) -> [String] {
        var values: [String] = []
        func dateLabel(_ d: ReminderDate) -> String {
            d.localDate.replacingOccurrences(of: "T", with: " ") + (d.timezone.map { " \($0)" } ?? "")
        }
        if let due = r.due { values.append("Due: " + dateLabel(due)) }
        if let start = r.start { values.append("Start: " + dateLabel(start)) }
        if r.priority > 0 {
            let priority = r.priority < 5 ? "High" : r.priority == 5 ? "Medium" : "Low"
            values.append("Priority: " + priority)
        }
        if let created = r.createdAt { values.append("Created: " + created.formatted(date: .abbreviated, time: .shortened)) }
        if let completed = r.completedAt { values.append("Completed: " + completed.formatted(date: .abbreviated, time: .shortened)) }
        if let modified = r.modifiedAt { values.append("Modified: " + modified.formatted(date: .abbreviated, time: .shortened)) }
        return values
    }
    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let message = store.message {
                HStack { Label(message, systemImage: "checkmark.circle.fill").foregroundStyle(.green); Spacer(); if let url = savedURL { Button("Show in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }.buttonStyle(.borderless) } }.font(.caption)
            }
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Picker("Format", selection: $store.format) { ForEach(ExportFormat.allCases) { f in Text(f.label).tag(f) } }.pickerStyle(.segmented).frame(width: 260)
                    Text(store.format.detail).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(store.listSelection.count) lists\n\(store.selectedCount) reminders").font(.caption).monospacedDigit().foregroundStyle(.secondary).multilineTextAlignment(.trailing)
                Button { export() } label: { Label("Export…", systemImage: "square.and.arrow.up") }.buttonStyle(.borderedProminent).controlSize(.large).disabled(!store.canExport || exporting)
            }
        }.padding(16)
    }
    private func detail(_ r: ReminderRecord) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(r.title.isEmpty ? "Untitled" : r.title).font(.title2.bold()).textSelection(.enabled)
            Text(store.listName(r.listID)).font(.caption).foregroundStyle(.secondary)
            Text(r.completed ? "Completed (read only)" : "Incomplete (read only)").font(.caption).foregroundStyle(.secondary)
            ForEach(metadata(r), id: \.self) { value in Text(value).font(.caption).foregroundStyle(.secondary).textSelection(.enabled) }
            if let url = r.url { Text(url).textSelection(.enabled).font(.body) }
            Divider()
            ScrollView { Text(r.notes ?? "No notes").textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading) }
            HStack { Spacer(); Button("Done") { inspector = nil }.keyboardShortcut(.defaultAction) }
        }.padding(22).frame(minWidth: 420, idealWidth: 500, minHeight: 280, idealHeight: 420)
    }
    private func export() {
        // Freeze both selection and format before the save dialogue appears.
        let snapshot = store.snapshot, format = store.format
        let panel = NSSavePanel()
        panel.title = "Export selected reminders"; panel.nameFieldStringValue = "reminders.\(format.fileExtension)"
        panel.allowedContentTypes = [UTType(filenameExtension: format.fileExtension) ?? .plainText]
        panel.canCreateDirectories = true
        exporting = true
        panel.begin { response in
            Task { @MainActor in
                defer { exporting = false }
                guard response == .OK, let url = panel.url else { return }
                do {
                    let data = try ExportWriter.encode(snapshot, format: format)
                    try data.write(to: url, options: .atomic)
                    savedURL = url; store.message = "Exported \(snapshot.reminders.count) reminders to \(url.lastPathComponent)"
                } catch { store.exportError = error.localizedDescription }
            }
        }
    }
}


// Native AppKit checkbox: exposes the mixed state to accessibility and supports keyboard focus.
@MainActor private struct MixedCheckbox: NSViewRepresentable {
    let state: SelectionState
    let enabled: Bool
    let label: String
    let action: () -> Void

    final class Coordinator: NSObject {
        var action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }
        @objc func clicked(_ sender: NSButton) { action() }
    }

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(checkboxWithTitle: "", target: context.coordinator, action: #selector(Coordinator.clicked(_:)))
        button.allowsMixedState = true
        button.setAccessibilityLabel(label)
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.action = action
        button.isEnabled = enabled
        switch state {
        case .none: button.state = .off
        case .partial: button.state = .mixed
        case .all: button.state = .on
        }
        button.setAccessibilityLabel(label)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSButton, context: Context) -> CGSize? {
        CGSize(width: 18, height: 18)
    }
}
