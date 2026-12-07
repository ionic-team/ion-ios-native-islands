#if canImport(UIKit)
    import UIKit

    /// The `nativeTestId` property the page sends with an island's `data-testid`. It becomes the island
    /// view's `accessibilityIdentifier`, which UI tests such as XCUITest find views by.
    public enum NativeIslandTestId {
        /// Names `island`'s view when `properties` carry a test ID. A host that makes island views
        /// itself, such as a native list for its cells, calls this after `create` and `update`.
        public static func apply(_ properties: [String: Any], to island: NativeIsland) {
            guard let id = properties["nativeTestId"] as? String, !id.isEmpty, id.count <= 256 else { return }
            island.view.accessibilityIdentifier = id
        }
    }
#endif
