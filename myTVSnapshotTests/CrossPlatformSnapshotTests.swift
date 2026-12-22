import XCTest
import SwiftUI
import UIKit
@testable import myTV

@MainActor
final class CrossPlatformSnapshotTests: XCTestCase {
    private var defaults: UserDefaults!
    private var defaultsSuite: String!

    override func setUp() async throws {
        try await super.setUp()
        defaultsSuite = "myTV.CrossPlatform.Snapshots.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: defaultsSuite))
        UserDefaults.standard.set("stub", forKey: "developer.source")
        UserDefaults.standard.set("success", forKey: "developer.scenario")
    }

    override func tearDown() async throws {
        if let defaultsSuite { defaults?.removePersistentDomain(forName: defaultsSuite) }
        defaults = nil
        UserDefaults.standard.removeObject(forKey: "developer.source")
        UserDefaults.standard.removeObject(forKey: "developer.scenario")
        try await super.tearDown()
    }

    private func render<V: View>(_ view: V, size: CGSize) -> UIImage {
        let controller = UIHostingController(rootView: view.frame(width: size.width, height: size.height))
        controller.view.bounds = CGRect(origin: .zero, size: size)
        controller.view.backgroundColor = .systemBackground
        controller.view.layoutIfNeeded()
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            controller.view.drawHierarchy(in: controller.view.bounds, afterScreenUpdates: true)
        }
    }

    func testChannelListSnapshotsAcrossIOSIPadOSAndMacOS() async throws {
        let viewModel = AppDI.shared.makeChannelListViewModel(favorites: FavoriteChannelStore(defaults: defaults))
        await viewModel.load()

        let canvases: [(String, CGSize)] = [
            ("ios-channel-list", CGSize(width: 390, height: 844)),
            ("ipados-channel-list", CGSize(width: 1024, height: 768)),
            ("macos-channel-list", CGSize(width: 1280, height: 800))
        ]

        for (name, size) in canvases {
            let image = render(ChannelListView(viewModel: viewModel), size: size)
            XCTAssertEqual(image.size.width, size.width, accuracy: 1.0, name)
            XCTAssertEqual(image.size.height, size.height, accuracy: 1.0, name)
            XCTAssertNotNil(image.pngData(), "Snapshot PNG failed for \(name)")
        }
    }
}
