import Foundation

public struct ReminderList: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let source: String
    public init(id: String, title: String, source: String) {
        self.id = id; self.title = title; self.source = source
    }
}

/// The date's original components are retained, even for floating and all-day dates.
public struct ReminderDate: Codable, Hashable, Sendable {
    public let localDate: String
    public let timezone: String?
    public let allDay: Bool
    public init(_ components: DateComponents) {
        let date = String(format: "%04d-%02d-%02d", components.year ?? 0, components.month ?? 0, components.day ?? 0)
        allDay = components.hour == nil && components.minute == nil
        if allDay { localDate = date }
        else { localDate = date + String(format: "T%02d:%02d:%02d", components.hour ?? 0, components.minute ?? 0, components.second ?? 0) }
        timezone = components.timeZone?.identifier
    }
}

public struct ReminderRecord: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let listID: String
    public let title: String
    public let notes: String?
    public let url: String?
    public let completed: Bool
    public let priority: Int
    public let start: ReminderDate?
    public let due: ReminderDate?
    public let createdAt: Date?
    public let modifiedAt: Date?
    public let completedAt: Date?
    public init(id: String, listID: String, title: String, notes: String? = nil, url: String? = nil,
                completed: Bool = false, priority: Int = 0, start: ReminderDate? = nil, due: ReminderDate? = nil,
                createdAt: Date? = nil, modifiedAt: Date? = nil, completedAt: Date? = nil) {
        self.id=id; self.listID=listID; self.title=title; self.notes=notes; self.url=url
        self.completed=completed; self.priority=priority; self.start=start; self.due=due
        self.createdAt=createdAt; self.modifiedAt=modifiedAt; self.completedAt=completedAt
    }
}

public struct ExportSnapshot: Codable, Sendable {
    public let schemaVersion: Int
    public let exportedAt: Date
    public let lists: [ReminderList]
    public let reminders: [ReminderRecord]
    public init(lists: [ReminderList], reminders: [ReminderRecord], exportedAt: Date = Date()) {
        self.schemaVersion = 1; self.exportedAt = exportedAt; self.lists = lists; self.reminders = reminders
    }
    public func selecting(listIDs: Set<String>, reminderIDs: Set<String>? = nil, includeCompleted: Bool = true) -> ExportSnapshot {
        let chosenLists = lists.filter { listIDs.contains($0.id) }
        let records = reminders.filter {
            listIDs.contains($0.listID) && (includeCompleted || !$0.completed) && (reminderIDs?.contains($0.id) ?? true)
        }
        return ExportSnapshot(lists: chosenLists, reminders: records, exportedAt: Date())
    }
}

public enum ExportFormat: String, CaseIterable, Identifiable, Sendable {
    case json, csv, markdown
    public var id: String { rawValue }
    public var fileExtension: String { self == .markdown ? "md" : rawValue }
    public var label: String { self == .markdown ? "Markdown" : rawValue.uppercased() }
    public var detail: String {
        switch self {
        case .json: return "Structured, lossless text fields and list metadata"
        case .csv: return "Spreadsheet-ready, protected against formula execution"
        case .markdown: return "Readable lists for notes and AI assistants"
        }
    }
}

public enum ExportWriter {
    public static func encode(_ snapshot: ExportSnapshot, format: ExportFormat) throws -> Data {
        switch format {
        case .json:
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
            return try encoder.encode(snapshot)
        case .csv: return Data(csv(snapshot).utf8)
        case .markdown: return Data(markdown(snapshot).utf8)
        }
    }

    private static func iso(_ date: Date?) -> String {
        date.map { ISO8601DateFormatter().string(from: $0) } ?? ""
    }
    // Quoted RFC 4180 fields; formulas are prefixed with an apostrophe to keep
    // untrusted reminder text inert when opened in common spreadsheet apps.
    private static func cell(_ text: String) -> String {
        let trimmed = text.drop(while: { $0.isWhitespace || $0.isNewline })
        let dangerous = trimmed.first.map { "=+-@".contains($0) } ?? false
        let control = text.first == "\t" || text.first == "\r" || text.first == "\n"
        let protected = (dangerous || control ? "'" : "") + text
        return "\"" + protected.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
    public static func csv(_ snapshot: ExportSnapshot) -> String {
        let headers = ["list_id", "list", "account", "id", "title", "notes", "url", "completed", "priority", "start", "start_timezone", "start_all_day", "due", "due_timezone", "due_all_day", "created_at", "modified_at", "completed_at"]
        let lists = Dictionary(snapshot.lists.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var lines = [headers.map(cell).joined(separator: ",")]
        for r in snapshot.reminders {
            let list = lists[r.listID]
            let fields: [String] = [r.listID, list?.title ?? "", list?.source ?? "", r.id, r.title, r.notes ?? "", r.url ?? "", String(r.completed), String(r.priority), r.start?.localDate ?? "", r.start?.timezone ?? "", r.start.map { String($0.allDay) } ?? "", r.due?.localDate ?? "", r.due?.timezone ?? "", r.due.map { String($0.allDay) } ?? "", iso(r.createdAt), iso(r.modifiedAt), iso(r.completedAt)]
            lines.append(fields.map(cell).joined(separator: ","))
        }
        // BOM keeps Cyrillic and other UTF-8 characters legible in Excel.
        return "\u{FEFF}" + lines.joined(separator: "\r\n") + "\r\n"
    }
    private static func literal(_ text: String) -> String {
        var result = ""
        for char in text { if "\\`*_{}[]<>()#+-.!|".contains(char) { result += "\\" }; result.append(char) }
        return result
    }
    private static func singleLine(_ text: String) -> String {
        literal(text.replacingOccurrences(of: "\r\n", with: " ").replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\r", with: " "))
    }
    public static func markdown(_ snapshot: ExportSnapshot) -> String {
        var lines = ["# Reminders export", "", "Exported: \(iso(snapshot.exportedAt))", "", "\(snapshot.lists.count) lists · \(snapshot.reminders.count) reminders", ""]
        let grouped = Dictionary(grouping: snapshot.reminders, by: \.listID)
        for list in snapshot.lists {
            lines += ["## \(singleLine(list.title))", "", "Account: \(singleLine(list.source))", ""]
            for r in grouped[list.id] ?? [] {
                lines.append("- [\(r.completed ? "x" : " ")] \(singleLine(r.title))")
                if let due = r.due { lines.append("  - Due: \(due.localDate)\(due.timezone.map { " (\($0))" } ?? "")") }
                if let url = r.url { lines.append("  - URL: \(singleLine(url))") }
                if let notes = r.notes, !notes.isEmpty {
                    lines.append("  - Notes:")
                    for line in notes.components(separatedBy: .newlines) { lines.append("    > \(literal(line))") }
                }
            }
            lines.append("")
        }
        return lines.joined(separator: "\n") + "\n"
    }
}

/// Shared, deterministic presentation logic; export membership never depends on sort order.
public enum SelectionState: Equatable, Sendable {
    case none, partial, all
    public init(ids: Set<String>, selected: Set<String>) {
        let count = ids.intersection(selected).count
        self = count == 0 ? .none : count == ids.count ? .all : .partial
    }
    /// Clicking a mixed checkbox selects everything; clicking a checked one clears it.
    public var nextIsSelected: Bool { self != .all }
}

public enum ReminderSort: String, CaseIterable, Identifiable, Sendable {
    case title, dueDate, createdDate, completedDate, priority
    public var id: String { rawValue }
    public var label: String {
        switch self {
        case .title: return "Title"
        case .dueDate: return "Due date"
        case .createdDate: return "Creation date"
        case .completedDate: return "Completion date"
        case .priority: return "Priority"
        }
    }

    /// Missing dates and unset priorities always sort last, including descending.
    public func sorted(_ records: [ReminderRecord], ascending: Bool) -> [ReminderRecord] {
        func compare<T: Comparable>(_ a: T?, _ b: T?) -> ComparisonResult {
            switch (a, b) {
            case (nil, nil): return .orderedSame
            case (nil, _): return .orderedDescending
            case (_, nil): return .orderedAscending
            case (let a?, let b?):
                if a == b { return .orderedSame }
                return (ascending ? a < b : a > b) ? .orderedAscending : .orderedDescending
            }
        }
        // EventKit stores priority 1 (highest) to 9 (lowest); 0 means unset.
        func rank(_ r: ReminderRecord) -> Int? {
            guard (1...9).contains(r.priority) else { return nil }
            return r.priority
        }
        return records.sorted { a, b in
            let order: ComparisonResult
            switch self {
            case .title:
                let titleOrder = a.title.localizedStandardCompare(b.title)
                order = ascending || titleOrder == .orderedSame ? titleOrder :
                    (titleOrder == .orderedAscending ? .orderedDescending : .orderedAscending)
            case .dueDate: order = compare(a.due?.localDate, b.due?.localDate)
            case .createdDate: order = compare(a.createdAt, b.createdAt)
            case .completedDate: order = compare(a.completedAt, b.completedAt)
            case .priority: order = compare(rank(a), rank(b))
            }
            if order != .orderedSame { return order == .orderedAscending }
            let titleOrder = a.title.localizedStandardCompare(b.title)
            if titleOrder != .orderedSame { return titleOrder == .orderedAscending }
            return a.id < b.id
        }
    }
}
