#if canImport(UIKit) && canImport(WebKit)
    import UIKit
    import WebKit
    import XCTest
    @testable import IONNativeIslandsLib

    final class NativeIslandsFirstFrameTests: XCTestCase {
        private final class TrackingIsland: NativeIsland {
            let view = UIView()
            var createCalls: [[String: Any]] = []
            var createdAtSizes: [CGSize] = []
            var updateCalls: [[String: Any]] = []
            var destroyCalls = 0

            func create(properties: [String: Any]) {
                createCalls.append(properties)
                createdAtSizes.append(view.bounds.size)
            }

            func update(properties: [String: Any]) {
                updateCalls.append(properties)
            }

            func onDestroy() {
                destroyCalls += 1
            }
        }

        private let type = "fixture.firstFrameIsland"
        private var created: [TrackingIsland] = []
        private var suiteName = ""
        private var store = UserDefaults.standard

        override func setUpWithError() throws {
            try super.setUpWithError()
            created = []
            NativeIslandsRegistry.register(componentName: type) { [unowned self] in
                let island = TrackingIsland()
                created.append(island)
                return island
            }
            suiteName = "io.ionic.nativeislands.tests.\(UUID().uuidString)"
            store = try XCTUnwrap(UserDefaults(suiteName: suiteName))
            let hero = IslandComponent(
                id: "hero",
                rect: IslandRect(x: 24, y: 64, width: 180, height: 120, cornerRadii: NICornerRadii(uniform: 12)),
                scrollPath: [],
                plane: .overlay,
                coordinateSpace: .viewport,
                interactive: true,
                active: true
            )
            NativeIslandsLaunchCache.save(
                NativeIslandsLaunchCache.Snapshot(
                    canvasColor: nil,
                    order: ["hero"],
                    entries: [NativeIslandsLaunchCache.Entry(component: hero, type: type, properties: ["headline": "Cached"])]
                ),
                to: store
            )
        }

        override func tearDown() {
            store.removePersistentDomain(forName: suiteName)
            super.tearDown()
        }

        /// A window-sized root holding the first frame, as a host shows it before its WebView.
        private func showFirstFrame() throws -> (root: UIView, layer: UIView) {
            let root = UIView(frame: CGRect(x: 0, y: 0, width: 402, height: 874))
            let layer = try XCTUnwrap(NativeIslandsFirstFrame.makeView(store: store))
            layer.frame = root.bounds
            root.addSubview(layer)
            return (root, layer)
        }

        func testFirstFrameShowsTheLaunchFrameWithoutTouches() throws {
            let (root, layer) = try showFirstFrame()

            let island = try XCTUnwrap(created.first)
            XCTAssertEqual(created.count, 1)
            XCTAssertEqual(island.createCalls.first?["headline"] as? String, "Cached")
            XCTAssertEqual(island.createdAtSizes, [CGSize(width: 180, height: 120)])
            XCTAssertFalse(layer.isUserInteractionEnabled)
            XCTAssertEqual(island.view.convert(island.view.bounds, to: root), CGRect(x: 24, y: 64, width: 180, height: 120))
        }

        func testControllerTakesTheFirstFrameIslandsOver() throws {
            let (root, layer) = try showFirstFrame()
            let island = try XCTUnwrap(created.first)
            let webView = WKWebView(frame: root.bounds)
            root.insertSubview(webView, belowSubview: layer)
            let controller = NativeIslandsController { _, _ in }
            controller.launchCacheStore = store
            controller.ensureContainer(webView: webView)
            defer { controller.dispose() }

            XCTAssertNil(layer.superview)
            XCTAssertEqual(created.count, 1)
            XCTAssertEqual(island.createCalls.count, 1)
            XCTAssertEqual(island.destroyCalls, 0)
            XCTAssertTrue(island.view.isDescendant(of: webView))
            XCTAssertEqual(island.view.convert(island.view.bounds, to: root), CGRect(x: 24, y: 64, width: 180, height: 120))

            // The page's create updates the island the first frame made.
            controller.applyLayout(
                components: [[
                    "id": "hero",
                    "type": type,
                    "plane": "overlay",
                    "coordinateSpace": "viewport",
                    "scrollPath": [String](),
                    "interactive": true,
                    "active": true,
                    "rect": ["x": 24, "y": 64, "w": 180, "h": 120, "r": [12, 12, 12, 12]],
                ]],
                order: ["hero"],
                exclusions: [:],
                cutouts: [:],
                failure: { XCTFail("\($0): \($1)") }
            )
            controller.command(island: "hero", type: type, method: "create", params: ["headline": "Live"], instance: 1) { _ in }
            XCTAssertEqual(created.count, 1)
            XCTAssertEqual(island.createCalls.count, 1)
            XCTAssertEqual(island.updateCalls.last?["headline"] as? String, "Live")
        }

        func testFirstFrameIslandsAreDestroyedWhenNothingTakesThemOver() throws {
            let (_, layer) = try showFirstFrame()
            let island = try XCTUnwrap(created.first)

            layer.removeFromSuperview()
            XCTAssertEqual(island.destroyCalls, 1)
        }

        func testFirstFrameIslandsAreDestroyedWhenTheLaunchCacheIsOff() throws {
            let (root, layer) = try showFirstFrame()
            let island = try XCTUnwrap(created.first)
            let webView = WKWebView(frame: root.bounds)
            root.insertSubview(webView, belowSubview: layer)
            let controller = NativeIslandsController { _, _ in }
            controller.launchCacheEnabled = false
            controller.ensureContainer(webView: webView)
            defer { controller.dispose() }

            XCTAssertNil(layer.superview)
            XCTAssertEqual(island.destroyCalls, 1)
            XCTAssertEqual(created.count, 1)
        }

        func testNoFirstFrameWithoutALaunchFrameOrItsTypes() {
            store.removeObject(forKey: NativeIslandsLaunchCache.storageKey)
            XCTAssertNil(NativeIslandsFirstFrame.makeView(store: store))

            let unregistered = IslandComponent(
                id: "other",
                rect: IslandRect(x: 0, y: 0, width: 10, height: 10, cornerRadii: NICornerRadii(uniform: 0)),
                scrollPath: [],
                plane: .overlay,
                coordinateSpace: .viewport,
                interactive: true,
                active: true
            )
            NativeIslandsLaunchCache.save(
                NativeIslandsLaunchCache.Snapshot(
                    canvasColor: nil,
                    order: ["other"],
                    entries: [NativeIslandsLaunchCache.Entry(component: unregistered, type: "fixture.unregistered", properties: [:])]
                ),
                to: store
            )
            XCTAssertNil(NativeIslandsFirstFrame.makeView(store: store))
            XCTAssertTrue(created.isEmpty)
        }
    }
#endif
