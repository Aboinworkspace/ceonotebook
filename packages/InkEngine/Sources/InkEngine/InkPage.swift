import Foundation

/// A reversible change to a page's ink. The document op log records these.
public enum InkOp: Hashable, Sendable {
    case add([Stroke])
    case remove([Stroke])
}

/// Strokes on one page in drawing order, plus unlimited undo/redo for the session.
///
/// Every edit goes through `apply(_:)`. Undo replays the inverse op; `remove` remembers each stroke's
/// original position so undoing an erase puts ink back underneath later strokes, not on top.
public struct InkPage: Sendable {
    public private(set) var strokes: [Stroke] = []
    private var undoStack: [Entry] = []
    private var redoStack: [Entry] = []

    private struct Entry: Sendable {
        let op: InkOp
        /// For removals: the index each removed stroke had, in ascending order.
        let positions: [Int]
    }

    public init(strokes: [Stroke] = []) { self.strokes = strokes }

    public var canUndo: Bool { !undoStack.isEmpty }
    public var canRedo: Bool { !redoStack.isEmpty }

    /// Applies an edit and makes it undoable. Clears the redo stack.
    /// Returns the strokes that actually changed, so the renderer can invalidate only their tiles.
    @discardableResult
    public mutating func apply(_ op: InkOp) -> [Stroke] {
        guard let entry = perform(op, positions: nil) else { return [] }
        undoStack.append(entry)
        redoStack.removeAll()
        return entry.op.strokes
    }

    @discardableResult
    public mutating func undo() -> [Stroke] {
        guard let entry = undoStack.popLast() else { return [] }
        revert(entry)
        redoStack.append(entry)
        return entry.op.strokes
    }

    @discardableResult
    public mutating func redo() -> [Stroke] {
        guard let entry = redoStack.popLast() else { return [] }
        _ = perform(entry.op, positions: entry.positions)
        undoStack.append(entry)
        return entry.op.strokes
    }

    public func stroke(id: UUID) -> Stroke? { strokes.first { $0.id == id } }

    private mutating func perform(_ op: InkOp, positions: [Int]?) -> Entry? {
        switch op {
        case .add(let added):
            let existing = Set(strokes.map(\.id))
            let fresh = added.filter { !existing.contains($0.id) }
            guard !fresh.isEmpty else { return nil }
            strokes.append(contentsOf: fresh)
            return Entry(op: .add(fresh), positions: [])
        case .remove(let removed):
            let ids = Set(removed.map(\.id))
            var found: [(index: Int, stroke: Stroke)] = []
            for (index, stroke) in strokes.enumerated() where ids.contains(stroke.id) {
                found.append((index, stroke))
            }
            guard !found.isEmpty else { return nil }
            strokes.removeAll { ids.contains($0.id) }
            return Entry(op: .remove(found.map(\.stroke)), positions: found.map(\.index))
        }
    }

    private mutating func revert(_ entry: Entry) {
        switch entry.op {
        case .add(let added):
            let ids = Set(added.map(\.id))
            strokes.removeAll { ids.contains($0.id) }
        case .remove(let removed):
            // Positions are ascending original indices, so inserting in order restores the layout.
            for (stroke, index) in zip(removed, entry.positions) {
                strokes.insert(stroke, at: min(index, strokes.count))
            }
        }
    }
}

extension InkOp {
    var strokes: [Stroke] {
        switch self {
        case .add(let strokes), .remove(let strokes): return strokes
        }
    }
}
