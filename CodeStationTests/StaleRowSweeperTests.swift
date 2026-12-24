import XCTest
@testable import CodeStation

final class StaleRowSweeperTests: XCTestCase {

    private final class Rows: NSObject, NSTableViewDataSource, NSTableViewDelegate {
        let count: Int

        init(count: Int) {
            self.count = count
        }

        func numberOfRows(in tableView: NSTableView) -> Int { count }

        func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
            NSTextField(labelWithString: "Row \(row)")
        }
    }

    private var rows: Rows!

    private func makeTable(rowCount: Int) -> (table: NSTableView, container: NSView) {
        rows = Rows(count: rowCount)
        let table = NSTableView(frame: NSRect(x: 0, y: 0, width: 200, height: 300))
        table.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier("name")))
        table.dataSource = rows
        table.delegate = rows
        let scroll = NSScrollView(frame: table.frame)
        scroll.documentView = table
        let container = NSView(frame: table.frame)
        container.addSubview(scroll)
        table.reloadData()
        for row in 0..<rowCount {
            _ = table.rowView(atRow: row, makeIfNecessary: true)
        }
        return (table, container)
    }

    // MARK: - Stale rows

    func testRowsTheTableManagesAreKept() {
        let table = makeTable(rowCount: 3).table
        XCTAssertEqual(table.subviews.compactMap { $0 as? NSTableRowView }.count, 3)
        XCTAssertEqual(StaleRowSweeper.staleRowViews(in: table), [])
    }

    func testRowViewTheTableDoesNotManageIsStale() {
        let table = makeTable(rowCount: 3).table
        let leftover = NSTableRowView(frame: NSRect(x: 0, y: 20, width: 200, height: 24))
        table.addSubview(leftover)

        XCTAssertEqual(StaleRowSweeper.staleRowViews(in: table), [leftover])
    }

    func testOtherSubviewsOfTheTableAreNotStaleRows() {
        let table = makeTable(rowCount: 2).table
        table.addSubview(NSView(frame: .zero))

        XCTAssertEqual(StaleRowSweeper.staleRowViews(in: table), [])
    }

    // MARK: - Finding the table

    func testNearestTableIsFoundFromASiblingBranch() {
        let (table, container) = makeTable(rowCount: 1)
        let branch = NSView(frame: .zero)
        let sweeper = NSView(frame: .zero)
        branch.addSubview(sweeper)
        container.addSubview(branch)

        XCTAssertTrue(StaleRowSweeper.nearestTable(to: sweeper) === table)
    }

    func testNearestTableIsNilWithoutATable() {
        let container = NSView(frame: .zero)
        let sweeper = NSView(frame: .zero)
        container.addSubview(sweeper)

        XCTAssertNil(StaleRowSweeper.nearestTable(to: sweeper))
    }

    func testNearestTableIsNilForAViewOutsideAnyHierarchy() {
        XCTAssertNil(StaleRowSweeper.nearestTable(to: NSView(frame: .zero)))
    }
}
