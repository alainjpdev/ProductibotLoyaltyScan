import Foundation

/// Configuración dinámica de Supabase para Productibot Loyalty Scan (iOS).
///
/// 1. Lee los valores guardados en UserDefaults (caché local) o usa el respaldo actual.
/// 2. Al arrancar llama a `refreshRemoteConfig()` contra https://app.tarjetatop.com/api/app-config.
/// 3. Si en el futuro cambia la base de datos en Vercel, la app se actualiza sola sin recompilar.
struct Configuration {
    static let remoteConfigURL = URL(string: "https://app.tarjetatop.com/api/app-config")!

    private static let defaultURLString = "https://fpmpmoltoijhoruxqsdf.supabase.co"
    private static let defaultAnonKey = "sb_publishable_6IPsbChJ8y--xDWHyoulmA_UCY2LgyG"
    private static let defaultStoreId = "c3ad358a-6412-412e-87f9-8c50986b3298"

    private static let keyURL = "tarjetatop_remote_supabase_url"
    private static let keyAnon = "tarjetatop_remote_supabase_anon_key"
    private static let keyStore = "tarjetatop_remote_default_store_id"

    static var supabaseURL: URL {
        let saved = UserDefaults.standard.string(forKey: keyURL)
        if let saved, saved.hasPrefix("https://"), let url = URL(string: saved) {
            return url
        }
        return URL(string: defaultURLString)!
    }

    static var supabaseAnonKey: String {
        let saved = UserDefaults.standard.string(forKey: keyAnon)
        return (saved?.isEmpty == false) ? saved! : defaultAnonKey
    }

    static var storeId: String {
        let saved = UserDefaults.standard.string(forKey: keyStore)
        return (saved?.isEmpty == false) ? saved! : defaultStoreId
    }

    private struct RemotePayload: Decodable {
        let supabaseUrl: String
        let supabaseAnonKey: String
        let defaultStoreId: String?
    }

    /// Descarga la configuración remota. Devuelve `true` si cambió la URL o la anon key.
    @discardableResult
    static func refreshRemoteConfig() async -> Bool {
        do {
            var req = URLRequest(url: remoteConfigURL)
            req.timeoutInterval = 8
            let (data, response) = try await URLSession.shared.data(for: req)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { return false }
            let payload = try JSONDecoder().decode(RemotePayload.self, from: data)
            guard payload.supabaseUrl.hasPrefix("https://"), !payload.supabaseAnonKey.isEmpty else { return false }

            let changed = payload.supabaseUrl != supabaseURL.absoluteString || payload.supabaseAnonKey != supabaseAnonKey
            UserDefaults.standard.set(payload.supabaseUrl, forKey: keyURL)
            UserDefaults.standard.set(payload.supabaseAnonKey, forKey: keyAnon)
            if let store = payload.defaultStoreId, !store.isEmpty {
                UserDefaults.standard.set(store, forKey: keyStore)
            }
            return changed
        } catch {
            return false
        }
    }
}
