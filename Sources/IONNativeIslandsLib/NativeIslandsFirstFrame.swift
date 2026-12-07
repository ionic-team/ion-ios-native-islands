#if canImport(UIKit)
    import UIKit

    /// The launch frame's islands, made before the WebView, for a host that shows a view in its first
    /// frame. A `NativeIslandsController` whose WebView shares that view's superview takes them over
    /// when it installs its container, so they are made once.
    public enum NativeIslandsFirstFrame {
        /// A view showing the cached launch frame's islands where the page last put them, on a layer
        /// that takes no touches; nil when there is no frame to show or one of its types is not
        /// registered yet. Size it to the WebView's frame.
        public static func makeView(store: UserDefaults = .standard) -> UIView? {
            guard
                let snapshot = NativeIslandsLaunchCache.load(from: store),
                snapshot.entries.allSatisfy({ NativeIslandsRegistry.factories.entry(for: $0.type) != nil })
            else {
                return nil
            }
            let layer = Layer(snapshot: snapshot)
            let entries = Dictionary(snapshot.entries.map { ($0.component.id, $0) }, uniquingKeysWith: { first, _ in first })
            // In the page's paint order, the underlay islands below the overlay ones.
            let painted = snapshot.order.compactMap { entries[$0] }
            for entry in painted.filter({ $0.component.plane == .underlay }) + painted.filter({ $0.component.plane == .overlay }) {
                let component = entry.component
                guard
                    let rect = component.rect,
                    let registration = NativeIslandsRegistry.factories.entry(for: entry.type)
                else {
                    continue
                }
                let island: NativeIsland
                do {
                    island = try registration.factory()
                } catch {
                    // The controller reports it if it fails there too.
                    layer.destroyIslands()
                    return nil
                }
                layer.islands[component.id] = island
                // Where the container puts an unturned island on an unscrolled page.
                let host = NativeIslandsHost(island: island.view)
                host.view.accessibilityElementsHidden = registration.accessibility == .web
                host.view.isHidden = false
                host.view.alpha = component.opacity
                host.view.frame = rect.cgRect
                host.draw(NIIslandBody(rect: rect, placed: rect.cgRect.size, zoom: 1, transform: nil))
                layer.addSubview(host.view)
                // Created once placed, as the controller creates the launch frame's islands.
                island.create(properties: entry.properties)
            }
            guard !layer.islands.isEmpty else { return nil }
            if painted.contains(where: { $0.component.plane == .underlay }) {
                // What the container fills under the page while islands show through it.
                layer.backgroundColor = NICanvasColor(snapshot.canvasColor)?.uiColor
            }
            return layer
        }

        /// Takes the islands of the first frame beside `webView`, with the snapshot they show, and
        /// removes its layer; nil when there is none.
        static func take(beside webView: UIView) -> (snapshot: NativeIslandsLaunchCache.Snapshot, islands: [String: NativeIsland])? {
            guard
                let layer = webView.superview?.subviews.lazy.compactMap({ $0 as? Layer }).first,
                !layer.taken
            else {
                return nil
            }
            layer.taken = true
            layer.islands.values.forEach { $0.view.removeFromSuperview() }
            layer.removeFromSuperview()
            return (layer.snapshot, layer.islands)
        }

        private final class Layer: UIView {
            let snapshot: NativeIslandsLaunchCache.Snapshot
            var islands: [String: NativeIsland] = [:]
            var taken = false

            init(snapshot: NativeIslandsLaunchCache.Snapshot) {
                self.snapshot = snapshot
                super.init(frame: .zero)
                // The islands are not interactive until the page lays them out.
                isUserInteractionEnabled = false
                accessibilityElementsHidden = true
            }

            @available(*, unavailable)
            required init?(coder: NSCoder) {
                fatalError("NativeIslandsFirstFrame is not loaded from an archive")
            }

            func destroyIslands() {
                islands.values.forEach { $0.onDestroy() }
                islands.removeAll()
            }

            override func didMoveToSuperview() {
                super.didMoveToSuperview()
                // Removed before a controller took the islands over: nothing else will destroy them.
                if superview == nil, !taken {
                    destroyIslands()
                }
            }
        }
    }
#endif
