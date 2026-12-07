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
    }
#endif
