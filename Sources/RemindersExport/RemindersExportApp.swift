import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ExportCore

@main struct RemindersExportApp: App {
    var body: some Scene {
        WindowGroup("Reminders Export") {
            ContentView().frame(minWidth: 790, minHeight: 540)
        }
        .defaultSize(width: 940, height: 640)
    }
}

@MainActor struct ContentView: View {
    @StateObject private var store = ReminderStore()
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
            VStack(alignment: .leading, spacing: 3) {
                Text("Reminders Export").font(.title2.bold())
                Text("Your reminders. Your files.").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { Task { await store.load() } } label: { Label("Refresh", systemImage: "arrow.clockwise") }
                .disabled(exporting)
            Label("Local only", systemImage: "lock.fill").font(.caption).foregroundStyle(.secondary)
        }.padding(16)
    }
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack { Text("Lists").font(.headline); Spacer(); Text("\(store.listSelection.count)/\(store.lists.count)").font(.caption).monospacedDigit().foregroundStyle(.secondary) }
            HStack { Button("All lists") { store.allLists() }; Button("None") { store.noLists() }; Spacer() }.buttonStyle(.borderless)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(store.lists) { list in
                        Toggle(isOn: Binding(get: { store.listSelection.contains(list.id) }, set: { store.toggleList(list.id, on: $0) })) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(list.title).fontWeight(.medium).lineLimit(1)
                                Text(list.source).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.toggleStyle(.checkbox).padding(.vertical, 8)
                        Divider().opacity(0.5)
                    }
                }
            }
            Spacer(minLength: 0)
        }.padding(14).background(.regularMaterial)
    }
    private var reminderPane: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Reminders").font(.headline)
                    Text("\(store.selectedCount) selected · \(store.eligible.count) available").font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                Spacer()
                Toggle("Include completed", isOn: $store.includeCompleted).toggleStyle(.checkbox)
            }.padding(15)
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search titles, notes, URLs", text: $store.search).textFieldStyle(.plain)
                if !store.search.isEmpty { Button { store.search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary) }.buttonStyle(.plain).accessibilityLabel("Clear search") }
            }.padding(9).background(.quaternary, in: RoundedRectangle(cornerRadius: 8)).padding(.horizontal, 15)
            HStack {
                Button("Select visible") { store.allVisible(true) }
                Button("Deselect visible") { store.allVisible(false) }
                Spacer()
                if !store.search.isEmpty { Text("Search only filters the preview").foregroundStyle(.secondary).font(.caption2) }
            }.buttonStyle(.borderless).padding(15)
            Divider()
            if store.visible.isEmpty {
                VStack(spacing: 12) { Image(systemName: "list.bullet.rectangle").font(.largeTitle).foregroundStyle(.secondary); Text(store.listSelection.isEmpty ? "Choose a list" : "No matching reminders").foregroundStyle(.secondary) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView { LazyVStack(spacing: 0) { ForEach(store.visible) { r in reminderRow(r) } } }
            }
        }
    }
    private func reminderRow(_ r: ReminderRecord) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Toggle(isOn: Binding(get: { store.itemSelection.contains(r.id) }, set: { store.toggleReminder(r.id, on: $0) })) { EmptyView() }.labelsHidden().toggleStyle(.checkbox).accessibilityLabel("Export \(r.title)")
            Image(systemName: r.completed ? "checkmark.circle.fill" : "circle").foregroundStyle(r.completed ? Color.green : Color.secondary)
            VStack(alignment: .leading, spacing: 3) {
                Text(r.title.isEmpty ? "Untitled" : r.title).lineLimit(2)
                HStack(spacing: 6) {
                    Text(store.listName(r.listID))
                    if let due = r.due { Text("· \(due.localDate.prefix(10))") }
                    if r.notes?.isEmpty == false { Image(systemName: "note.text") }
                    if r.url != nil { Image(systemName: "link") }
                }.font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button { inspector = r } label: { Image(systemName: "info.circle") }.buttonStyle(.borderless).accessibilityLabel("Show reminder details")
        }.padding(.horizontal, 15).padding(.vertical, 9)
        .overlay(alignment: .bottom) { Divider().padding(.leading, 15) }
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
            if let due = r.due { Label(due.localDate + (due.timezone.map { " · \($0)" } ?? ""), systemImage: "calendar") }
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
