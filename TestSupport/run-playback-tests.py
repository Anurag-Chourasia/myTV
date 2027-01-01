"""Exercise the real playback view model on macOS with local audio and service doubles."""
from pathlib import Path
import shutil, subprocess, tempfile, wave, json
root = Path(__file__).resolve().parents[1]
localization_version = json.loads((root / 'Scripts/dependencies.json').read_text())['localizationkit']['version']
with tempfile.TemporaryDirectory(prefix='mytv-playback-') as temp:
    p = Path(temp)
    source = p / 'Sources/Playback'
    source.mkdir(parents=True)
    for relative in [
        'Presentation/Screens/StreamList/StreamListViewModel.swift',
        'Presentation/Screens/StreamList/StreamListViewModel+Playback.swift',
        'Presentation/Screens/StreamList/StreamListViewModel+Lifecycle.swift',
        'Domain/Entities/Stream.swift', 'Domain/Entities/Channel.swift',
        'Domain/UseCases/FetchStreamsForChannelUseCase.swift',
        'Domain/Repositories/ChannelRepository.swift',
        'Domain/Repositories/StreamHealthChecking.swift',
        'Domain/Services/ReachabilityService.swift', 'Domain/Services/Haptic/HapticService.swift'
    ]:
        original = root / 'myTV' / relative
        # HapticService only declares platform-independent enums/protocols.
        (source / original.name).write_text(original.read_text().replace('import UIKit', ''))
    shutil.copy2(root / 'TestSupport/PlaybackTests/ViewDependencies.swift', source)
    tests = p / 'Tests/PlaybackTests'
    tests.mkdir(parents=True)
    shutil.copy2(root / 'TestSupport/PlaybackTests/PlaybackTests.swift', tests)
    with wave.open(str(tests / 'silence.wav'), 'wb') as audio:
        audio.setnchannels(1); audio.setsampwidth(2); audio.setframerate(8000)
        audio.writeframes(bytes(16000))
    (p / 'Package.swift').write_text('''// swift-tools-version: 5.9
import PackageDescription
let package = Package(name: "Playback", platforms: [.macOS(.v14)], dependencies: [.package(url: "https://github.com/Anurag-Chourasia/LocalizationKit.git", exact: "LOCALIZATION_VERSION")], targets: [
    .target(name: "Playback", dependencies: [.product(name: "LocalizationKit", package: "LocalizationKit")]),
    .testTarget(name: "PlaybackTests", dependencies: ["Playback"], resources: [.process("silence.wav")])
], swiftLanguageVersions: [.v5])
'''.replace('LOCALIZATION_VERSION', localization_version))
    subprocess.run(['xcrun', 'swift', 'test', '--package-path', str(p), '--triple', 'arm64-apple-macosx14.0'], check=True)
