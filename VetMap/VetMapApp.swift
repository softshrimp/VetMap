import SwiftUI
#if canImport(Kingfisher)
import Kingfisher
#endif
#if canImport(FirebaseCore)
import FirebaseCore
#endif
#if canImport(FirebaseCrashlytics)
import FirebaseCrashlytics
#endif

@main
struct VetMapApp: App {
    private let launchTime = Date()
    init() {
        #if DEBUG
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-UITestSuppressPrompts") && arguments.contains("-UITestShowOnboarding") {
            // Set the persistent domain before AppStorage-backed views exist;
            // unlike a launch-default argument, this can later be changed by Start.
            UserDefaults.standard.set(false, forKey: "hasSeenOnboarding")
        }
        #endif
        configureFirebase()
        RatingPrompt.incrementLaunchCount()
        configureImageCache()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }

    private func configureFirebase() {
        #if canImport(FirebaseCore)
        guard let configPath = Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") else {
            print("Firebase: GoogleService-Info.plist not found — 使用本機資料。")
            return
        }

        guard let options = FirebaseOptions(contentsOfFile: configPath) else {
            print("Firebase: failed to parse GoogleService-Info.plist — 使用本機資料。")
            return
        }

        FirebaseApp.configure(options: options)
        #if canImport(FirebaseCrashlytics)
        Crashlytics.crashlytics().setCrashlyticsCollectionEnabled(true)
        #endif
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "unknown"
        print("VetMap v\(appVersion) (\(buildNumber)) — Firebase configured (\(String(format: "%.2f", Date().timeIntervalSince(launchTime)))s launch)")
        #else
        print("Firebase SDK not linked — 使用本機資料。")
        let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown"
        let buildNumber = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "unknown"
        print("VetMap v\(appVersion) (\(buildNumber)) — cold start (local mode)")
        #endif
    }
    private func configureImageCache() {
        #if canImport(Kingfisher)
        ImageCache.default.memoryStorage.config.totalCostLimit = 50 * 1024 * 1024 // 50MB
        ImageCache.default.diskStorage.config.sizeLimit = 200 * 1024 * 1024 // 200MB
        #endif
    }
}
