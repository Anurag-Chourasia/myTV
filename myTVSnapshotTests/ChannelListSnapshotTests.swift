import XCTest
import SwiftUI
import SnapshotTestKit
@testable import myTV

@MainActor
final class ChannelListSnapshotTests: XCTestCase {

    private var defaults: UserDefaults!
    private var defaultsSuite: String!
    private var appearanceState: SnapshotTestAppearance.State?

    override func setUp() async throws {
        try await super.setUp()
        appearanceState = SnapshotTestAppearance.enforceLightAppearance()
        defaultsSuite = "myTV.Snapshots.ChannelList.\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: defaultsSuite))
        for key in ["channelGrouping", "sectionSort", "channelSort", "channelLayout"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        UserDefaults.standard.set("stub", forKey: "developer.source")
        UserDefaults.standard.set("success", forKey: "developer.scenario")
    }

    override func tearDown() async throws {
        if let defaultsSuite { defaults?.removePersistentDomain(forName: defaultsSuite) }
        defaults = nil
        for key in ["developer.source", "developer.scenario", "channelGrouping", "sectionSort", "channelSort", "channelLayout"] {
            UserDefaults.standard.removeObject(forKey: key)
        }
        SnapshotTestAppearance.restore(appearanceState)
        appearanceState = nil
        try await super.tearDown()
    }

    private func makeViewModel() -> ChannelListViewModel {
        AppDI.shared.makeChannelListViewModel(favorites: FavoriteChannelStore(defaults: defaults))
    }

    // MARK: - Base Device: iPhone 11 (iOS 27.0)

    func testChannelListOnBaseDevice_iPhone11() async throws {
        guard SnapshotDevice.current == .iPhone11 else {
            throw XCTSkip("Skipping base iPhone 11 tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        // Tests all 3 ways: Light, Dark, and Accessibility on base iPhone 11
        SnapshotAssert.assertVariants(
            of: view,
            on: .iPhone11,
            named: "catalog",
            file: #filePath
        )
    }

    func testChannelListEmptyScenario_iPhone11() async throws {
        guard SnapshotDevice.current == .iPhone11 else {
            throw XCTSkip("Skipping base iPhone 11 tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        UserDefaults.standard.set("stub", forKey: "developer.source")
        UserDefaults.standard.set("empty", forKey: "developer.scenario")

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        SnapshotAssert.assertVariants(
            of: view,
            on: .iPhone11,
            named: "catalog-empty",
            file: #filePath
        )
    }

    func testChannelListOfflineScenario_iPhone11() async throws {
        guard SnapshotDevice.current == .iPhone11 else {
            throw XCTSkip("Skipping base iPhone 11 tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        UserDefaults.standard.set("stub", forKey: "developer.source")
        UserDefaults.standard.set("offline", forKey: "developer.scenario")

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        SnapshotAssert.assertVariants(
            of: view,
            on: .iPhone11,
            named: "catalog-offline",
            file: #filePath
        )
    }

    // MARK: - Foldable / Dual Aspect Device: iPhone Duo (iOS 27.1)

    func testChannelListOnFoldable_iPhoneDuo() async throws {
        guard SnapshotDevice.current == .iPhoneDuo else {
            throw XCTSkip("Skipping iPhone Duo tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        // Tests all 3 ways: Light, Dark, and Accessibility on iPhone Duo
        SnapshotAssert.assertVariants(
            of: view,
            on: .iPhoneDuo,
            named: "catalog",
            file: #filePath
        )
    }

    func testChannelListEmptyScenario_iPhoneDuo() async throws {
        guard SnapshotDevice.current == .iPhoneDuo else {
            throw XCTSkip("Skipping iPhone Duo tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        UserDefaults.standard.set("stub", forKey: "developer.source")
        UserDefaults.standard.set("empty", forKey: "developer.scenario")

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        SnapshotAssert.assertVariants(
            of: view,
            on: .iPhoneDuo,
            named: "catalog-empty",
            file: #filePath
        )
    }

    func testChannelListOfflineScenario_iPhoneDuo() async throws {
        guard SnapshotDevice.current == .iPhoneDuo else {
            throw XCTSkip("Skipping iPhone Duo tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        UserDefaults.standard.set("stub", forKey: "developer.source")
        UserDefaults.standard.set("offline", forKey: "developer.scenario")

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        SnapshotAssert.assertVariants(
            of: view,
            on: .iPhoneDuo,
            named: "catalog-offline",
            file: #filePath
        )
    }

    // MARK: - Standard Tablet Device: iPad (A16) (iPadOS 27.0)

    func testChannelListOnTablet_iPad() async throws {
        guard SnapshotDevice.current == .iPad else {
            throw XCTSkip("Skipping iPad tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        // Tests all 3 ways: Light, Dark, and Accessibility on Standard iPad
        SnapshotAssert.assertVariants(
            of: view,
            on: .iPad,
            named: "catalog",
            file: #filePath
        )
    }

    func testChannelListEmptyScenario_iPad() async throws {
        guard SnapshotDevice.current == .iPad else {
            throw XCTSkip("Skipping iPad tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        UserDefaults.standard.set("stub", forKey: "developer.source")
        UserDefaults.standard.set("empty", forKey: "developer.scenario")

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        SnapshotAssert.assertVariants(
            of: view,
            on: .iPad,
            named: "catalog-empty",
            file: #filePath
        )
    }

    func testChannelListOfflineScenario_iPad() async throws {
        guard SnapshotDevice.current == .iPad else {
            throw XCTSkip("Skipping iPad tests when running on \(SnapshotDevice.current?.rawValue ?? "unknown device")")
        }

        UserDefaults.standard.set("stub", forKey: "developer.source")
        UserDefaults.standard.set("offline", forKey: "developer.scenario")

        let viewModel = makeViewModel()
        await viewModel.load()
        let view = ChannelListView(viewModel: viewModel)

        SnapshotAssert.assertVariants(
            of: view,
            on: .iPad,
            named: "catalog-offline",
            file: #filePath
        )
    }
}
