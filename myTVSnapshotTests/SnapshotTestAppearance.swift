import UIKit

@MainActor
enum SnapshotTestAppearance {
    struct State {
        let previousAppearance: Any?
        let previousWindowStyles: [(ObjectIdentifier, UIUserInterfaceStyle)]
    }

    static func enforceLightAppearance() -> State {
        let defaults = UserDefaults.standard
        let previousAppearance = defaults.object(forKey: "appAppearance")
        defaults.set("light", forKey: "appAppearance")

        var previousWindowStyles: [(ObjectIdentifier, UIUserInterfaceStyle)] = []
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                previousWindowStyles.append((ObjectIdentifier(window), window.overrideUserInterfaceStyle))
                window.overrideUserInterfaceStyle = .light
                window.rootViewController?.overrideUserInterfaceStyle = .light
            }
        }

        return State(
            previousAppearance: previousAppearance,
            previousWindowStyles: previousWindowStyles
        )
    }

    static func restore(_ state: State?) {
        guard let state else { return }
        let defaults = UserDefaults.standard
        if let previous = state.previousAppearance {
            defaults.set(previous, forKey: "appAppearance")
        } else {
            defaults.removeObject(forKey: "appAppearance")
        }

        let styleByID = Dictionary(uniqueKeysWithValues: state.previousWindowStyles)
        for scene in UIApplication.shared.connectedScenes {
            guard let windowScene = scene as? UIWindowScene else { continue }
            for window in windowScene.windows {
                if let style = styleByID[ObjectIdentifier(window)] {
                    window.overrideUserInterfaceStyle = style
                    window.rootViewController?.overrideUserInterfaceStyle = style
                }
            }
        }
    }
}
