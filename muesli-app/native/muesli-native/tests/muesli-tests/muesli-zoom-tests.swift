// ───────────────────────────────────────────────────────────────
// MODULE: Muesli Zoom Tests
// ───────────────────────────────────────────────────────────────
import Foundation
import Testing
@testable import MuesliNativeApp

// These suites never touch the process-wide `MuesliTheme.zoom`, so they are safe in a parallel run.

@Suite("Zoom step ladder")
struct MuesliZoomStepTests {
    @Test("the ladder runs from 67 to 200 percent in browser steps")
    func ladderValues() {
        #expect(MuesliZoomStep.allCases.map(\.rawValue) == [67, 75, 80, 90, 100, 110, 125, 150, 175, 200])
        #expect(MuesliZoomStep.actualSize == .percent100)
    }

    @Test("larger and smaller walk the ladder and stop only at its ends")
    func ladderWalk() {
        let steps = MuesliZoomStep.allCases
        for (index, step) in steps.enumerated() {
            #expect(step.larger == (index + 1 < steps.count ? steps[index + 1] : nil))
            #expect(step.smaller == (index > 0 ? steps[index - 1] : nil))
        }
        #expect(MuesliZoomStep.percent200.larger == nil)
        #expect(MuesliZoomStep.percent67.smaller == nil)
    }

    @Test("actual size is exactly one, bit for bit")
    func actualSizeFactorIsExactlyOne() {
        #expect(MuesliZoomStep.percent100.factor.bitPattern == (1.0 as CGFloat).bitPattern)
        #expect(MuesliZoomStep.percent200.factor == 2)
        #expect(MuesliZoomStep.percent125.factor == 1.25)
    }
}

private final class NoticeBox: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func bump() { lock.lock(); value += 1; lock.unlock() }
    var count: Int { lock.lock(); defer { lock.unlock() }; return value }
}

@Suite("Zoom persistence")
struct MuesliZoomPersistenceTests {
    private func isolatedDefaults() throws -> (UserDefaults, String) {
        let name = "MuesliZoomPersistenceTests-\(UUID().uuidString)"
        return (try #require(UserDefaults(suiteName: name)), name)
    }

    @Test("the stored key is the one earlier launches wrote")
    func storedKeyIsTheOnDiskContract() {
        #expect(MuesliZoom.preferenceKey == "dashboard.zoom.v1")
        #expect(MuesliZoom.didChangeNotification.rawValue == "MuesliZoomDidChange")
    }

    @Test("a step change posts the change notice once with the model, and a no-op posts none")
    func stepChangePostsOneNotice() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let zoom = MuesliZoom(defaults: defaults)
        let box = NoticeBox()
        let token = NotificationCenter.default.addObserver(
            forName: MuesliZoom.didChangeNotification, object: zoom, queue: nil
        ) { _ in box.bump() }
        defer { NotificationCenter.default.removeObserver(token) }
        zoom.zoomIn()
        #expect(box.count == 1)
        zoom.set(.percent110)
        #expect(box.count == 1)
        zoom.set(.percent200)
        zoom.reset()
        #expect(box.count == 3)
        zoom.reset()
        #expect(box.count == 3)
    }

    @Test("a missing key opens at actual size")
    func missingKeyOpensAtActualSize() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let zoom = MuesliZoom(defaults: defaults)
        #expect(zoom.step == .percent100)
        #expect(zoom.factor == 1)
        #expect(zoom.isActualSize)
    }

    @Test("zooming in persists the new step for the next launch")
    func zoomInPersists() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let zoom = MuesliZoom(defaults: defaults)
        zoom.zoomIn()
        #expect(zoom.step == .percent110)
        #expect(defaults.integer(forKey: MuesliZoom.preferenceKey) == 110)
        #expect(MuesliZoom(defaults: defaults).step == .percent110)
    }

    @Test("zooming out persists the new step for the next launch")
    func zoomOutPersists() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let zoom = MuesliZoom(defaults: defaults)
        zoom.zoomOut()
        #expect(zoom.step == .percent90)
        #expect(MuesliZoom(defaults: defaults).step == .percent90)
    }

    @Test("values that are not on the ladder open at actual size", arguments: [0, 95, 500, -100])
    func offLadderValuesOpenAtActualSize(stored: Int) throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(stored, forKey: MuesliZoom.preferenceKey)
        #expect(MuesliZoom(defaults: defaults).step == .percent100)
    }

    @Test("a non-numeric stored value opens at actual size")
    func nonNumericValueOpensAtActualSize() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("huge", forKey: MuesliZoom.preferenceKey)
        #expect(MuesliZoom(defaults: defaults).step == .percent100)
    }

    @Test("every ladder value round trips through the store")
    func everyStepRoundTrips() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        for step in MuesliZoomStep.allCases {
            defaults.set(step.rawValue, forKey: MuesliZoom.preferenceKey)
            #expect(MuesliZoom(defaults: defaults).step == step)
        }
    }

    @Test("reset writes actual size")
    func resetWritesActualSize() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(150, forKey: MuesliZoom.preferenceKey)
        let zoom = MuesliZoom(defaults: defaults)
        #expect(zoom.step == .percent150)
        zoom.reset()
        #expect(zoom.step == .percent100)
        #expect(defaults.integer(forKey: MuesliZoom.preferenceKey) == 100)
    }

    @Test("the ends of the ladder ignore a further step and write nothing")
    func endsIgnoreFurtherSteps() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set(200, forKey: MuesliZoom.preferenceKey)
        let top = MuesliZoom(defaults: defaults)
        #expect(!top.canZoomIn)
        #expect(top.canZoomOut)
        // A sentinel shows whether the no-op step wrote to the store.
        defaults.set("sentinel", forKey: MuesliZoom.preferenceKey)
        top.zoomIn()
        #expect(top.step == .percent200)
        #expect(defaults.string(forKey: MuesliZoom.preferenceKey) == "sentinel")

        defaults.set(67, forKey: MuesliZoom.preferenceKey)
        let bottom = MuesliZoom(defaults: defaults)
        #expect(!bottom.canZoomOut)
        #expect(bottom.canZoomIn)
        defaults.set("sentinel", forKey: MuesliZoom.preferenceKey)
        bottom.zoomOut()
        #expect(bottom.step == .percent67)
        #expect(defaults.string(forKey: MuesliZoom.preferenceKey) == "sentinel")
    }

    @Test("an unchanged step writes nothing")
    func unchangedStepWritesNothing() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let zoom = MuesliZoom(defaults: defaults)
        zoom.reset()
        zoom.set(.percent100)
        #expect(defaults.object(forKey: MuesliZoom.preferenceKey) == nil)
    }

    @Test("an isolated store never changes the process-wide zoom")
    func isolatedStoreLeavesGlobalZoomAlone() throws {
        let (defaults, name) = try isolatedDefaults()
        defer { defaults.removePersistentDomain(forName: name) }
        let before = MuesliTheme.zoom.step
        let zoom = MuesliZoom(defaults: defaults)
        zoom.set(.percent175)
        #expect(MuesliTheme.zoom.step == before)
        #expect(zoom !== MuesliTheme.zoom)
    }
}
