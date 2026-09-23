import Foundation
import Testing
@testable import InkEngine

@Suite struct InkPageTests {
    private func stroke(_ x: Float) -> Stroke {
        Stroke(tool: .fountainPen, color: InkColor(rgb: 0x1C1B19), width: 2, createdAt: 0,
               points: [StrokePoint(x: x, y: 0), StrokePoint(x: x + 1, y: 1)])
    }

    @Test func addUndoRedo() {
        var page = InkPage()
        let first = stroke(0)
        let second = stroke(10)
        page.apply(.add([first]))
        page.apply(.add([second]))
        #expect(page.strokes == [first, second])

        #expect(page.undo() == [second])
        #expect(page.strokes == [first])
        #expect(page.canRedo)

        #expect(page.redo() == [second])
        #expect(page.strokes == [first, second])
        #expect(!page.canRedo)
    }

    @Test func undoingAnEraseRestoresOriginalOrder() {
        let strokes = (0..<5).map { stroke(Float($0)) }
        var page = InkPage(strokes: strokes)
        page.apply(.remove([strokes[1], strokes[3]]))
        #expect(page.strokes == [strokes[0], strokes[2], strokes[4]])
        page.undo()
        #expect(page.strokes == strokes)
        page.redo()
        #expect(page.strokes == [strokes[0], strokes[2], strokes[4]])
    }

    @Test func newEditClearsRedo() {
        var page = InkPage()
        page.apply(.add([stroke(0)]))
        page.undo()
        page.apply(.add([stroke(1)]))
        #expect(!page.canRedo)
    }

    @Test func noOpEditsAreNotRecorded() {
        let existing = stroke(0)
        var page = InkPage(strokes: [existing])
        #expect(page.apply(.add([existing])).isEmpty)
        #expect(page.apply(.remove([stroke(9)])).isEmpty)
        #expect(!page.canUndo)
        #expect(page.undo().isEmpty)
        #expect(page.redo().isEmpty)
    }

    @Test func removeRecordsOnlyStrokesThatExisted() {
        let kept = stroke(0)
        var page = InkPage(strokes: [kept])
        let changed = page.apply(.remove([kept, stroke(5)]))
        #expect(changed == [kept])
        #expect(page.stroke(id: kept.id) == nil)
        page.undo()
        #expect(page.stroke(id: kept.id) == kept)
    }

    @Test func longSessionUndoesToEmpty() {
        var page = InkPage()
        var rng = SeededRandom(seed: 8)
        for _ in 0..<500 {
            if Bool.random(using: &rng) || page.strokes.isEmpty {
                page.apply(.add([Fixtures.randomStroke(&rng)]))
            } else {
                page.apply(.remove([page.strokes.randomElement(using: &rng)!]))
            }
        }
        while page.canUndo { page.undo() }
        #expect(page.strokes.isEmpty)
    }

    @Test func boundsCoverAllPoints() throws {
        let stroke = Stroke(tool: .pencil, color: InkColor(rgb: 0), width: 1, createdAt: 0,
                            points: [StrokePoint(x: 3, y: -2), StrokePoint(x: -1, y: 8), StrokePoint(x: 5, y: 1)])
        let box = try #require(stroke.bounds)
        #expect(box.minX == -1 && box.minY == -2 && box.maxX == 5 && box.maxY == 8)
        #expect(Stroke(tool: .pencil, color: InkColor(rgb: 0), width: 1, createdAt: 0, points: []).bounds == nil)
    }
}
