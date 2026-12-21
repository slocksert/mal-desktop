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
        oauth = OAuthClient(config: OAuthConfig(clientID: clientID), http: URLSession.shared)
        if sampleData {
            let dir = FileManager.default.temporaryDirectory.appendingPathComponent("MALDesktopSample")
            cache = CacheStore(directory: dir)
            try? cache.save(SampleData.snapshot)
            tokens = InMemoryTokenStore(OAuthToken(accessToken: "", refreshToken: "", expiresAt: .distantFuture))
            service = SampleService()
        } else {
            cache = CacheStore(directory: directory)
            tokens = KeychainTokenStore(accessGroup: groupID)
            service = MALAPI(oauth: oauth, tokens: tokens, http: URLSession.shared)
        }
        if (try? tokens.load()) != nil {
            makeStore()
            Task { [weak self] in await self?.store?.refresh() }
        }
        observeWidgetChanges()
        LaunchAtLogin.unregisterAndQuitIfRequested()
        if !sampleData { LaunchAtLogin.apply() }
        observePanel()
        startTimer()
    }

    var newEpisodeCount: Int { store?.newEpisodeCount ?? 0 }

    var search: @Sendable (String) async throws -> [SearchResult] {
        let service = service
        return { try await service.search($0) }
    }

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
            await store?.refresh()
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
        store = nil
        phase = .loggedOut
        WidgetCenter.shared.reloadAllTimelines()
    }

    func panelOpened() async {
        store?.reloadFromCache()
        guard let store, !store.isRefreshing else { return }
        if let synced = store.syncedAt, Date().timeIntervalSince(synced) < 60 { return }
        await store.refresh()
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
            Task { @MainActor in model.store?.reloadFromCache() }
        }, "dev.slocksert.maldesktop.library-changed" as CFString, nil, .deliverImmediately)
    }

    private func startTimer() {
        timer = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(30 * 60))
                await self?.store?.refresh()
            }
        }
    }
}
