import Foundation
import XCTest
@testable import Switchboard

final class ProjectFileSystemObserverTests: XCTestCase {
    func testCoalescesRapidChangesForObservedProject() async throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let resolvedRoot = root.resolvingSymlinksInPath()

        let delivery = expectation(description: "File changes delivered")
        delivery.assertForOverFulfill = true
        let recorder = EventRecorder(expectation: delivery)
        let observer = ProjectFileSystemObserver(debounceInterval: 0.2) { paths in
            recorder.record(paths)
        }
        observer.observe(paths: [root.path])
        observer.receive(eventsAt: [resolvedRoot.appendingPathComponent("first.txt").path])
        try await Task.sleep(for: .milliseconds(50))
        observer.receive(eventsAt: [resolvedRoot.appendingPathComponent("nested/second.txt").path])

        await fulfillment(of: [delivery], timeout: 3)
        try await Task.sleep(for: .milliseconds(300))
        observer.stop()

        XCTAssertEqual(recorder.deliveryCount, 1)
        XCTAssertEqual(recorder.paths, [resolvedRoot.path])
    }
}

private final class EventRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private let expectation: XCTestExpectation
    private var recordedDeliveryCount = 0
    private var recordedPaths = Set<String>()

    init(expectation: XCTestExpectation) {
        self.expectation = expectation
    }

    var deliveryCount: Int {
        lock.withLock { recordedDeliveryCount }
    }

    var paths: Set<String> {
        lock.withLock { recordedPaths }
    }

    func record(_ paths: Set<String>) {
        lock.withLock {
            recordedDeliveryCount += 1
            recordedPaths.formUnion(paths)
        }
        expectation.fulfill()
    }
}
