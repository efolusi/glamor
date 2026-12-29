import Foundation
import Testing
@testable import Glamor

/// The position readout of a long table ("512–524 of 1,000") and its scroll thumb: which rows are in view at a scroll offset,
/// how the readout reads in en and id and to VoiceOver, when it shows, and a thumb never shorter than 20 that runs the whole track.
struct TablePositionTests {
    // MARK: Rows in view

    @Test func theRowsInViewAtTheTopOfAThousand() {
        let p = TablePosition(offset: 0, viewport: 416, rowHeight: 32, total: 1000)
        #expect(p == TablePosition(first: 0, last: 12, total: 1000))
    }

    @Test func scrolledToRow512TheReadoutNames512To524() throws {
        let p = try #require(TablePosition(offset: 511 * 32, viewport: 416, rowHeight: 32, total: 1000))
        #expect(p.first == 511 && p.last == 523)
        #expect(p.text(language: "en") == "512–524 of 1,000")
    }

    @Test func aRowHalfInViewCounts() throws {
        let p = try #require(TablePosition(offset: 16, viewport: 416, rowHeight: 32, total: 1000))
        #expect(p.first == 0 && p.last == 13)
    }

    @Test func theEndNeverPassesTheLastRow() throws {
        let p = try #require(TablePosition(offset: 1000 * 32 - 416, viewport: 416, rowHeight: 32, total: 1000))
        #expect(p.last == 999)
        #expect(p.text(language: "en") == "988–1,000 of 1,000")
        let over = try #require(TablePosition(offset: 40_000, viewport: 416, rowHeight: 32, total: 1000))
        #expect(over.first <= over.last && over.last == 999, "an overscroll past the end stays on the last row")
    }

    @Test func anOverscrollAboveTheTopStaysOnTheFirstRow() throws {
        let p = try #require(TablePosition(offset: -60, viewport: 416, rowHeight: 32, total: 1000))
        #expect(p.first == 0)
    }

    @Test func everyOffsetOfAThousandRowsGivesAValidRange() throws {
        for row in 0..<1000 {
            let p = try #require(TablePosition(offset: CGFloat(row) * 28, viewport: 300, rowHeight: 28, total: 1000))
            #expect(p.first == min(row, 1000 - 1) && p.first <= p.last && p.last <= 999)
        }
    }

    @Test func anEmptyTableHasNoPosition() {
        #expect(TablePosition(offset: 0, viewport: 416, rowHeight: 32, total: 0) == nil)
    }

    // MARK: Words

    @Test func indonesianWritesItsOwnWordAndGrouping() {
        #expect(TablePosition(first: 511, last: 523, total: 1000).text(language: "id") == "512–524 dari 1.000")
    }

    @Test func voiceOverReadsRowsAndTheTotal() {
        let p = TablePosition(first: 511, last: 523, total: 1000)
        #expect(p.spoken(language: "en") == "Rows 512 to 524 of 1,000")
        #expect(p.spoken(language: "id") == "Baris 512 sampai 524 dari 1.000")
    }

    @Test func theReadoutShowsFromAThousandRows() {
        #expect(!TablePosition.shows(total: 999))
        #expect(TablePosition.shows(total: 1000))
        #expect(TablePosition.shows(total: 120, from: 100))
    }

    // MARK: Thumb

    @Test func theThumbIsNeverShorterThan20() {
        let t = ScrollThumbGeometry(offset: 0, viewport: 416, content: 32_000, track: 416)
        #expect(t.length == 20)
        #expect(t.y == 0)
    }

    @Test func theThumbRunsTheWholeTrack() {
        let end = ScrollThumbGeometry(offset: 32_000 - 416, viewport: 416, content: 32_000, track: 416)
        #expect(end.y + end.length == 416)
        let mid = ScrollThumbGeometry(offset: (32_000 - 416) / 2, viewport: 416, content: 32_000, track: 416)
        #expect(abs(mid.y - (416 - 20) / 2) < 0.001)
    }

    @Test func aShortListHasAProportionalThumb() {
        let t = ScrollThumbGeometry(offset: 0, viewport: 400, content: 800, track: 400)
        #expect(t.length == 200)
    }

    @Test func overscrollKeepsTheThumbInTheTrack() {
        let low = ScrollThumbGeometry(offset: -50, viewport: 416, content: 32_000, track: 416)
        let high = ScrollThumbGeometry(offset: 40_000, viewport: 416, content: 32_000, track: 416)
        #expect(low.y == 0 && high.y + high.length == 416)
    }

    @Test func draggingTheThumbMapsBackToTheOffset() {
        let t = ScrollThumbGeometry(offset: 0, viewport: 416, content: 32_000, track: 416)
        #expect(t.offset(forThumbY: 0) == 0)
        let end: CGFloat = 32_000 - 416
        #expect(abs(t.offset(forThumbY: 396) - end) < 0.001)
        #expect(abs(t.offset(forThumbY: 1000) - end) < 0.001, "a drag past the end stops at the end")
    }
}
