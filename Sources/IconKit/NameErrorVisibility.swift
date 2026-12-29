/// Decides when the sidebar shows the name error, so a new, still blank document doesn't open on one. The error
/// shows once the user has left the name field (typed in or not), or has tried to save, and the name is invalid.
public struct NameErrorVisibility: Equatable {
    private var armed = false

    public init() {}

    /// The name field lost keyboard focus.
    public mutating func fieldLostFocus() { armed = true }

    /// The user pressed Save or Command-S.
    public mutating func saveAttempted() { armed = true }

    /// Whether to show the name error for `doc` now.
    public func shows(for doc: IconDocument) -> Bool {
        armed && (try? IconExporter.folderName(for: doc)) == nil
    }
}
