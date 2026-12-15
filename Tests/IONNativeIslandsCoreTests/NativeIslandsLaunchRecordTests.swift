#if canImport(UIKit) && canImport(WebKit)
    import UIKit
    import WebKit
    import XCTest
    @testable import IONNativeIslandsLib

    /// The launch record: which launches show it, and which saves may replace or clear it.
    final class NativeIslandsLaunchRecordTests: XCTestCase {
        private final class RecordingIsland: NativeIsland {
            let view = UIView()
            var created: [[String: Any]] = []

            func create(properties: [String: Any]) {
                created.append(properties)
            }

            func update(properties _: [String: Any]) {}
        }

        private let suiteName = "io.ionic.nativeislands.tests.\(UUID().uuidString)"
        private lazy var store = UserDefaults(suiteName: suiteName) ?? .standard

        override func tearDown() {
            store.removePersistentDomain(forName: suiteName)
        }

        /// A type name no other test registers.
        private func uniqueType(_ name: String) -> String {
            "fixture.\(name).\(UUID().uuidString.prefix(8))"
        }

        private func entry(id: String, type: String, y: Double, properties: [String: Any]) -> NativeIslandsLaunchCache.Entry {
            NativeIslandsLaunchCache.Entry(
                component: IslandComponent(
                    id: id,
                    rect: IslandRect(x: 0, y: y, width: 402, height: 100, cornerRadii: NICornerRadii(uniform: 0)),
                    scrollPath: [],
                    plane: .overlay,
                    coordinateSpace: .viewport,
                    interactive: true,
                    active: true
                ),
                type: type,
                properties: properties
            )
        }

        private func seedRecord(_ entries: [NativeIslandsLaunchCache.Entry]) {
            NativeIslandsLaunchCache.save(
                NativeIslandsLaunchCache.Snapshot(canvasColor: nil, order: entries.map(\.component.id), entries: entries),
                to: store
            )
        }

        private func component(id: String, type: String, y: Double) -> [String: Any] {
            [
                "id": id,
                "type": type,
                "plane": "overlay",
                "coordinateSpace": "viewport",
                "scrollPath": [String](),
                "interactive": true,
                "active": true,
                "rect": ["x": 0, "y": y, "w": 402, "h": 100, "r": [0, 0, 0, 0]],
            ]
        }

        /// A controller on a WebView in `parent`, with the launch cache on or off while it installs.
        private func makeController(in parent: UIView, showLaunchFrame: Bool) -> NativeIslandsController {
            let webView = WKWebView(frame: parent.bounds)
            parent.addSubview(webView)
            let controller = NativeIslandsController { _, _ in }
            controller.launchCacheStore = store
            controller.launchCacheEnabled = showLaunchFrame
            controller.ensureContainer(webView: webView)
            controller.launchCacheEnabled = true
            return controller
        }

        private func savedProperties(_ id: String) -> [String: Any]? {
            NativeIslandsLaunchCache.load(from: store)?.entries.first { $0.component.id == id }?.properties
        }

        /// Capacitor loads plugins in no fixed order, so the plugin that registers a cached type can
        /// load after Native Islands has installed its container.
        func testLaunchFrameShowsWhenACachedTypeRegistersAfterTheContainerInstalls() throws {
            let headerType = uniqueType("header")
            let listType = uniqueType("list")
            var made: [String: RecordingIsland] = [:]
            NativeIslandsRegistry.register(componentName: headerType) {
                let island = RecordingIsland()
                made[headerType] = island
                return island
            }
            seedRecord([
                entry(id: "header", type: headerType, y: 0, properties: ["name": "Camille"]),
                entry(id: "list", type: listType, y: 100, properties: ["items": ["Salut"]]),
            ])

            let parent = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            let controller = makeController(in: parent, showLaunchFrame: true)
            defer { controller.dispose() }
            XCTAssertTrue(made.isEmpty)

            NativeIslandsRegistry.register(componentName: listType) {
                let island = RecordingIsland()
                made[listType] = island
                return island
            }

            let header = try XCTUnwrap(made[headerType], "the header was not built")
            let list = try XCTUnwrap(made[listType], "the list was not built")
            XCTAssertEqual(header.created.first?["name"] as? String, "Camille")
            XCTAssertEqual(list.created.first?["items"] as? [String], ["Salut"])
            XCTAssertNotNil(header.view.superview)
            XCTAssertNotNil(list.view.superview)
        }

        func testALayoutSavedBeforeItsIslandsAreCreatedKeepsTheLastRecord() {
            let cachedType = uniqueType("cached")
            let pageType = uniqueType("page")
            NativeIslandsRegistry.register(componentName: cachedType) { RecordingIsland() }
            NativeIslandsRegistry.register(componentName: pageType) { RecordingIsland() }
            seedRecord([entry(id: "cached", type: cachedType, y: 0, properties: ["name": "Camille"])])

            let parent = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            let controller = makeController(in: parent, showLaunchFrame: false)
            defer { controller.dispose() }
            let layOut = {
                controller.applyLayout(
                    components: [self.component(id: "fresh", type: pageType, y: 0)],
                    order: ["fresh"],
                    exclusions: [:],
                    cutouts: [:],
                    failure: { XCTFail("\($0): \($1)") }
                )
            }

            // The page lays out first, and its creates follow in a later turn. A reset writes the
            // save the layout asked for.
            layOut()
            controller.reset()
            XCTAssertEqual(savedProperties("cached")?["name"] as? String, "Camille")
            XCTAssertNil(savedProperties("fresh"))

            layOut()
            controller.command(island: "fresh", type: pageType, method: "create", params: ["name": "Léa"], instance: 1) { _ in }
            controller.reset()
            XCTAssertNil(savedProperties("cached"))
            XCTAssertEqual(savedProperties("fresh")?["name"] as? String, "Léa")
        }

        func testAnEarlyLayoutWithoutIslandsKeepsTheLastRecordUntilTheHostGoes() {
            let cachedType = uniqueType("cached")
            NativeIslandsRegistry.register(componentName: cachedType) { RecordingIsland() }
            seedRecord([entry(id: "cached", type: cachedType, y: 0, properties: ["name": "Camille"])])

            let parent = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            let controller = makeController(in: parent, showLaunchFrame: false)

            controller.applyLayout(components: [], order: [], exclusions: [:], cutouts: [:], failure: { XCTFail("\($0): \($1)") })
            controller.reset()
            XCTAssertEqual(savedProperties("cached")?["name"] as? String, "Camille")

            controller.dispose()
            XCTAssertNil(NativeIslandsLaunchCache.load(from: store))
        }

        func testOnlyAFirstLayoutSoonAfterLaunchIsCachedAndOnlyWhileTheScreenSettles() {
            XCTAssertTrue(NativeIslandsLaunchCache.inLaunchWindow(started: 0, firstLayout: 2, now: 4))
            XCTAssertFalse(NativeIslandsLaunchCache.inLaunchWindow(started: 0, firstLayout: 2, now: 6))
            // A page that loads the islands with a later screen sends its first layout only once there.
            XCTAssertFalse(NativeIslandsLaunchCache.inLaunchWindow(started: 0, firstLayout: 90, now: 90))
        }

        func testLoadingRemovesARecordFromBeforeTheLaunchWindowRule() {
            store.set(Data("{}".utf8), forKey: NativeIslandsLaunchCache.oldStorageKey)
            XCTAssertNil(NativeIslandsLaunchCache.load(from: store))
            XCTAssertNil(store.object(forKey: NativeIslandsLaunchCache.oldStorageKey))
        }

        /// A page in use that has not laid out shows no islands, so a launch frame still up then
        /// belongs to another screen.
        func testATouchBeforeThePageLaysOutTakesTheLaunchFrameDownAndStopsSaving() throws {
            let cachedType = uniqueType("cached")
            var made: [RecordingIsland] = []
            NativeIslandsRegistry.register(componentName: cachedType) {
                let island = RecordingIsland()
                made.append(island)
                return island
            }
            seedRecord([entry(id: "cached", type: cachedType, y: 0, properties: ["name": "Camille"])])

            let parent = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            let controller = makeController(in: parent, showLaunchFrame: true)
            defer { controller.dispose() }
            let shown = try XCTUnwrap(made.first, "the launch frame did not show")
            XCTAssertNotNil(shown.view.superview)

            let container = try XCTUnwrap(parent.subviews.first?.subviews.lazy.compactMap { $0 as? NativeIslandsContainer }.first)
            container.onPageTouch?()
            let tornDown = expectation(description: "the launch frame came down")
            DispatchQueue.main.async { tornDown.fulfill() }
            wait(for: [tornDown], timeout: 10)
            XCTAssertNil(shown.view.superview)
            XCTAssertNil(NativeIslandsLaunchCache.load(from: store))

            controller.applyLayout(
                components: [component(id: "later", type: cachedType, y: 0)],
                order: ["later"],
                exclusions: [:],
                cutouts: [:],
                failure: { XCTFail("\($0): \($1)") }
            )
            controller.command(island: "later", type: cachedType, method: "create", params: ["name": "Léa"], instance: 1) { _ in }
            controller.reset()
            XCTAssertNil(NativeIslandsLaunchCache.load(from: store))
        }
    }
#endif
