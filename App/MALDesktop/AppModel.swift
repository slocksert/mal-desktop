import AppKit
import AuthenticationServices
import Foundation
import MALKit
import Observation
import os
import WidgetKit

@MainActor @Observable
final class AppModel {
    enum Phase { case loggedOut, ready }

    private(set) var phase: Phase = .loggedOut
    private(set) var store: LibraryStore?
    private(set) var isSigningIn = false
    private(set) var loginError: String?

    @ObservationIgnored let imageCache: ImageCache
    @ObservationIgnored private let cache: CacheStore
    @ObservationIgnored private let widgetQueue: EpisodeQueue
    @ObservationIgnored private let tokens: TokenStore
    @ObservationIgnored private let oauth: OAuthClient
    @ObservationIgnored private let service: LibraryService
    @ObservationIgnored private let auth = AuthSession()
    @ObservationIgnored private var timer: Task<Void, Never>?
    @ObservationIgnored private var prefetch: Task<Void, Never>?

    init(sampleData: Bool = UserDefaults.standard.bool(forKey: "useSampleData")) {
        let info = Bundle.main.infoDictionary ?? [:]
        let clientID = info["MALClientID"] as? String ?? ""
        let groupID = info["AppGroupID"] as? String ?? ""
        let directory = CacheStore.appGroupDirectory(groupID: groupID)
        imageCache = ImageCache(directory: directory, http: URLSession.shared)
        widgetQueue = EpisodeQueue(directory: directory)
        oauth = OAuthClient(config: OAuthConfig(clientID: clientID), http: URLSession.shared)
        if sampleData {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("MALDesktopSample")
            cache = CacheStore(directory: dir)
            try? cache.save(SampleData.snapshot)
            tokens = InMemoryTokenStore(OAuthToken(accessToken: "", refreshToken: "", expiresAt: .distantFuture))
            service = SampleService()
        } else {
            cache = CacheStore(directory: directory)
            tokens = KeychainTokenStore()
            service = MALAPI(oauth: oauth, tokens: tokens, http: URLSession.shared)
        }
        if (try? tokens.load()) != nil {
            makeStore()
            Task { [weak self] in await self?.refreshLibrary() }
        } else {
            cache.clear()
            widgetQueue.clear()
        }
        observeWidgetChanges()
        LaunchAtLogin.unregisterAndQuitIfRequested()
        if !sampleData { LaunchAtLogin.apply() }
        observePanel()
        startTimer()
    }

    var newEpisodeCount: Int { store?.newEpisodeCount ?? 0 }

    @ObservationIgnored private(set) lazy var searchModel = SearchModel(service: service)

    func signIn() async {
        guard !isSigningIn else { return }
        isSigningIn = true
        loginError = nil
        defer { isSigningIn = false }
        let verifier = PKCE.makeVerifier()
        let state = PKCE.makeState()
        do {
            let callback = try await auth.authorize(url: oauth.authorizationURL(verifier: verifier, state: state), callbackScheme: "maldesktop")
            let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
            guard items.first(where: { $0.name == "state" })?.value == state,
                  let code = items.first(where: { $0.name == "code" })?.value else {
                loginError = String(localized: "Sign-in failed. Try again.")
                return
            }
            try tokens.save(try await oauth.exchange(code: code, verifier: verifier))
            makeStore()
            await refreshLibrary()
        } catch ASWebAuthenticationSessionError.canceledLogin {
            return
        } catch {
            Logger(subsystem: "dev.slocksert.maldesktop", category: "auth").error("sign-in failed: \(String(describing: error), privacy: .public)")
            loginError = String(localized: "Sign-in failed. Try again.")
        }
    }

    func signOut() {
        store?.deactivate()
        try? tokens.clear()
        cache.clear()
        widgetQueue.clear()
        store = nil
        searchModel.reset()
        phase = .loggedOut
        WidgetCenter.shared.reloadAllTimelines()
    }

    func panelOpened() async {
        store?.reloadFromCache()
        await sendWidgetQueue()
        guard let store, !store.isRefreshing else { return }
        if let synced = store.syncedAt, Date().timeIntervalSince(synced) < 60 { return }
        await store.refresh()
    }

    private func refreshLibrary() async {
        await sendWidgetQueue()
        await store?.refresh()
    }

    /// The widget has no login, so its +1 taps wait in the queue until the app sends them.
    private func sendWidgetQueue() async {
        guard let store else { return }
        let queued = widgetQueue.load()
        guard !queued.isEmpty else { return }
        widgetQueue.remove(await store.sendQueued(queued))
    }

    private func makeStore() {
        store = LibraryStore(service: service, cache: cache,
                             onChange: { [weak self] in self?.libraryChanged() },
                             onUnauthorized: { [weak self] in self?.signOut() })
        phase = .ready
    }

    private func libraryChanged() {
        WidgetCenter.shared.reloadAllTimelines()
        let covers = store?.entries.compactMap(\.anime.coverURL) ?? []
        let imageCache = imageCache
        let previous = prefetch
        prefetch = Task.detached {
            await previous?.value
            await imageCache.prefetch(covers)
            await MainActor.run { WidgetCenter.shared.reloadAllTimelines() }
        }
    }

    private func observePanel() {
        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                Task { await self.panelOpened() }
            }
        }
    }

    private func observeWidgetChanges() {
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), observer, { _, observer, _, _, _ in
            guard let observer else { return }
            let model = Unmanaged<AppModel>.fromOpaque(observer).takeUnretainedValue()
            Task { @MainActor in
                model.store?.reloadFromCache()
                await model.sendWidgetQueue()
            }
        }, "dev.slocksert.maldesktop.library-changed" as CFString, nil, .deliverImmediately)
    }

    private func startTimer() {
        timer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30 * 60))
                await self?.refreshLibrary()
            }
        }
    }
}
