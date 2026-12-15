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

        func testAnIslandItsScrollerAndClipsLeaveWholeIsKeptAndOneTheyCutIsNot() {
            let zero = NICornerRadii(uniform: 0)
            let screen = IslandScrollContainer(
                id: "screen",
                rect: IslandRect(x: 0, y: 56, width: 400, height: 800, cornerRadii: zero),
                scrollPath: [],
                contentWidth: 400,
                contentHeight: 2000,
                offsetX: 0,
                offsetY: 120
            )
            let stage = IslandRegion(
                rect: IslandRect(x: 0, y: 56, width: 400, height: 800, cornerRadii: zero),
                scrollPath: [],
                coordinateSpace: .document
            )
            func island(y: CGFloat) -> IslandComponent {
                var component = IslandComponent(
                    id: "button",
                    rect: IslandRect(x: 24, y: y, width: 200, height: 40, cornerRadii: zero),
                    scrollPath: ["screen"],
                    plane: .overlay,
                    coordinateSpace: .document,
                    interactive: true,
                    active: true
                )
                component.clips = [stage]
                return component
            }
            let scrollers = ["screen": screen]
            // Saved while scrolled: a launch starts at the top, where the rect already puts it.
            XCTAssertTrue(NativeIslandsLaunchCache.keepsWhole(island(y: 80)) { scrollers[$0] })
            XCTAssertFalse(NativeIslandsLaunchCache.keepsWhole(island(y: 830)) { scrollers[$0] }, "cut by the screen's edge")
            XCTAssertFalse(NativeIslandsLaunchCache.keepsWhole(island(y: 1400)) { scrollers[$0] }, "below the screen")
            XCTAssertFalse(NativeIslandsLaunchCache.keepsWhole(island(y: 80)) { _ in nil }, "a scroller it does not know")
            var moving = screen
            moving.motionPath = ["slide"]
            XCTAssertFalse(NativeIslandsLaunchCache.keepsWhole(island(y: 80)) { _ in moving }, "a scroller that moves")
        }

        /// Almost every screen scrolls. The next launch shows its island where the page last placed
        /// it, before the page lays out, and the page's layout then takes it over in place.
        func testTheNextLaunchShowsAnIslandInAScrollingScreenWhereThePagePlacedIt() throws {
            let type = uniqueType("button")
            var made: [RecordingIsland] = []
            NativeIslandsRegistry.register(componentName: type) {
                let island = RecordingIsland()
                made.append(island)
                return island
            }
            let screen: [String: Any] = [
                "id": "screen",
                "rect": ["x": 0, "y": 56, "w": 402, "h": 818, "r": [0, 0, 0, 0]],
                "scrollPath": [String](),
                "coordinateSpace": "viewport",
                "contentWidth": 402,
                "contentHeight": 2000,
                "offsetX": 0,
                "offsetY": 0,
            ]
            var button = component(id: "button", type: type, y: 0)
            button["scrollPath"] = ["screen"]
            button["rect"] = ["x": 24, "y": 186, "w": 220, "h": 48, "r": [24, 24, 24, 24]]
            let expected = CGRect(x: 24, y: 186, width: 220, height: 48)

            let firstParent = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            let first = makeController(in: firstParent, showLaunchFrame: false)
            defer { first.dispose() }
            first.applyLayout(
                components: [button],
                scrollContainers: [screen],
                order: ["button"],
                exclusions: [:],
                cutouts: [:],
                failure: { XCTFail("\($0): \($1)") }
            )
            first.command(
                island: "button",
                type: type,
                method: "create",
                params: ["label": "Use precise location"],
                instance: 1
            ) { _ in }
            first.reset()
            XCTAssertEqual(savedProperties("button")?["label"] as? String, "Use precise location")

            let parent = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            let next = makeController(in: parent, showLaunchFrame: true)
            defer { next.dispose() }
            let shown = try XCTUnwrap(made.last, "the launch frame did not show")
            XCTAssertEqual(shown.created.first?["label"] as? String, "Use precise location")
            XCTAssertEqual(shown.view.convert(shown.view.bounds, to: parent), expected)

            next.applyLayout(
                components: [button],
                scrollContainers: [screen],
                order: ["button"],
                exclusions: [:],
                cutouts: [:],
                failure: { XCTFail("\($0): \($1)") }
            )
            XCTAssertTrue(made.last === shown, "the page's layout built a second button")
            XCTAssertEqual(shown.view.convert(shown.view.bounds, to: parent), expected)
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
