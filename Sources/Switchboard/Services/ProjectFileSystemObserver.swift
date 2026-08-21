import CoreServices
import Foundation

final class ProjectFileSystemObserver: @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.oneo.switchboard.file-system-observer")
    private let debounceInterval: TimeInterval
    private let handler: @Sendable (Set<String>) -> Void
    private var stream: FSEventStreamRef?
    private var roots: [String] = []
    private var pendingRoots = Set<String>()
    private var pendingDelivery: DispatchWorkItem?

    init(
        debounceInterval: TimeInterval = 0.75,
        handler: @escaping @Sendable (Set<String>) -> Void
    ) {
        self.debounceInterval = debounceInterval
        self.handler = handler
    }

    deinit {
        stopStream()
    }

    func observe(paths: [String]) {
        queue.sync {
            stopStream()
            pendingDelivery?.cancel()
            pendingDelivery = nil
            pendingRoots.removeAll()
            roots = Array(Set(paths.map(Self.normalize))).sorted()
            startStream()
        }
    }

    func stop() {
        queue.sync {
            stopStream()
            pendingDelivery?.cancel()
            pendingDelivery = nil
            pendingRoots.removeAll()
            roots.removeAll()
        }
    }

    private func startStream() {
        guard !roots.isEmpty else { return }

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )
        let flags = FSEventStreamCreateFlags(
            kFSEventStreamCreateFlagUseCFTypes
                | kFSEventStreamCreateFlagFileEvents
                | kFSEventStreamCreateFlagNoDefer
        )
        guard let stream = FSEventStreamCreate(
            kCFAllocatorDefault,
            Self.eventCallback,
            &context,
            roots as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            0.25,
            flags
        ) else { return }

        self.stream = stream
        FSEventStreamSetDispatchQueue(stream, queue)
        guard FSEventStreamStart(stream) else {
            FSEventStreamInvalidate(stream)
            FSEventStreamRelease(stream)
            self.stream = nil
            return
        }
    }

    private func stopStream() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }

    func receive(eventsAt paths: [String]) {
        queue.async { [weak self] in
            self?.record(eventsAt: paths)
        }
    }

    private func record(eventsAt paths: [String]) {
        for path in paths {
            if let root = roots.first(where: { path == $0 || path.hasPrefix($0 + "/") }) {
                pendingRoots.insert(root)
            }
        }
        guard !pendingRoots.isEmpty else { return }

        pendingDelivery?.cancel()
        let delivery = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let changedRoots = pendingRoots
            pendingRoots.removeAll()
            pendingDelivery = nil
            handler(changedRoots)
        }
        pendingDelivery = delivery
        queue.asyncAfter(deadline: .now() + debounceInterval, execute: delivery)
    }

    private static func normalize(_ path: String) -> String {
        URL(fileURLWithPath: path)
            .standardizedFileURL
            .resolvingSymlinksInPath()
            .path
    }

    private static let eventCallback: FSEventStreamCallback = {
        _, context, _, eventPaths, _, _ in
        guard let context else { return }
        let observer = Unmanaged<ProjectFileSystemObserver>
            .fromOpaque(context)
            .takeUnretainedValue()
        let paths = Unmanaged<CFArray>
            .fromOpaque(eventPaths)
            .takeUnretainedValue() as? [String] ?? []
        observer.receive(eventsAt: paths)
    }
}
