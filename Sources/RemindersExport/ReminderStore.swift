import Foundation
import EventKit
import SwiftUI
#if os(macOS)
import ExportCore
#endif

@MainActor final class ReminderStore: ObservableObject {
    enum Phase: Equatable { case idle, loading, ready, denied, failed(String) }
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var lists: [ReminderList] = []
    @Published private(set) var records: [ReminderRecord] = []
    @Published var listSelection: Set<String> = []
    @Published var itemSelection: Set<String> = []
    @Published var includeCompleted = true
    @Published var format: ExportFormat = .json
    @Published var search = ""
    @Published var message: String?
    @Published var exportError: String?
    private let eventStore = EKEventStore()
    private var didLoad = false

    var eligible: [ReminderRecord] {
        records.filter { listSelection.contains($0.listID) && (includeCompleted || !$0.completed) }
    }
    var visible: [ReminderRecord] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return eligible }
        return eligible.filter { r in
            r.title.localizedCaseInsensitiveContains(query) || (r.notes?.localizedCaseInsensitiveContains(query) ?? false) || (r.url?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }
    var selectedCount: Int { eligible.lazy.filter { self.itemSelection.contains($0.id) }.count }
    var canExport: Bool { phase == .ready && !listSelection.isEmpty && (selectedCount > 0 || eligible.isEmpty) }
    var snapshot: ExportSnapshot {
        ExportSnapshot(lists: lists, reminders: records).selecting(listIDs: listSelection, reminderIDs: itemSelection, includeCompleted: includeCompleted)
    }

    func startIfAuthorized() async {
        if EKEventStore.authorizationStatus(for: .reminder) == .fullAccess { await load() }
    }
    func authorizeAndLoad() async {
        guard phase != .loading else { return }
        phase = .loading
        do {
            let granted = try await eventStore.requestFullAccessToReminders()
            guard granted else { phase = .denied; return }
            await load()
        } catch { phase = .failed(error.localizedDescription) }
    }
    func load() async {
        guard EKEventStore.authorizationStatus(for: .reminder) == .fullAccess else {
            phase = .denied; lists = []; records = []; listSelection = []; itemSelection = []; return
        }
        phase = .loading; message = nil
        do {
            let calendars = eventStore.calendars(for: .reminder)
            let newLists = calendars.map { ReminderList(id: $0.calendarIdentifier, title: $0.title, source: $0.source.title) }
                .sorted { ($0.source + " / " + $0.title).localizedStandardCompare($1.source + " / " + $1.title) == .orderedAscending }
            let fetched: [EKReminder]
            if calendars.isEmpty { fetched = [] }
            else {
                let predicate = eventStore.predicateForReminders(in: calendars)
                fetched = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[EKReminder], Error>) in
                    eventStore.fetchReminders(matching: predicate) { reminders in
                        if let reminders { continuation.resume(returning: reminders) }
                        else { continuation.resume(throwing: FetchError.noResult) }
                    }
                }
            }
            let newRecords = fetched.map { r in
                ReminderRecord(id: r.calendarItemIdentifier, listID: r.calendar.calendarIdentifier,
                               title: r.title ?? "", notes: r.notes, url: r.url?.absoluteString,
                               completed: r.isCompleted, priority: r.priority,
                               start: r.startDateComponents.map(ReminderDate.init), due: r.dueDateComponents.map(ReminderDate.init),
                               createdAt: r.creationDate, modifiedAt: r.lastModifiedDate, completedAt: r.completionDate)
            }
            let listIDs = Set(newLists.map(\.id)), itemIDs = Set(newRecords.map(\.id))
            if !didLoad {
                listSelection = listIDs; itemSelection = itemIDs; didLoad = true
            } else {
                // Preserve previous selection; newly discovered lists/items are not silently included.
                listSelection.formIntersection(listIDs); itemSelection.formIntersection(itemIDs)
            }
            lists = newLists; records = newRecords; phase = .ready
        } catch { phase = .failed(error.localizedDescription) }
    }
    func toggleList(_ id: String, on: Bool) {
        if on { listSelection.insert(id); itemSelection.formUnion(records.filter { $0.listID == id }.map(\.id)) }
        else { listSelection.remove(id); itemSelection.subtract(records.filter { $0.listID == id }.map(\.id)) }
    }
    func toggleReminder(_ id: String, on: Bool) {
        if on { itemSelection.insert(id) } else { itemSelection.remove(id) }
    }
    func allLists() { listSelection = Set(lists.map(\.id)); itemSelection = Set(records.map(\.id)) }
    func noLists() { listSelection = []; itemSelection = [] }
    func allVisible(_ on: Bool) {
        let ids = Set(visible.map(\.id)); if on { itemSelection.formUnion(ids) } else { itemSelection.subtract(ids) }
    }
    func listName(_ id: String) -> String { lists.first { $0.id == id }?.title ?? "" }
    private enum FetchError: LocalizedError {
        case noResult
        var errorDescription: String? { "Reminders could not be read. Refresh and try again." }
    }
}
