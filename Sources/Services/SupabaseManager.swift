import Foundation
@preconcurrency import Supabase

enum ScanResultType: Sendable {
    case visit
    case reward
    case error
}

struct ScanProcessResult: Identifiable, Sendable {
    let id = UUID()
    let type: ScanResultType
    let title: String
    let subtitle: String
    let clientName: String?
    let detail: String?
    let isCycleUnlocked: Bool
    let timestamp: Date
    
    init(type: ScanResultType, title: String, subtitle: String, clientName: String? = nil, detail: String? = nil, isCycleUnlocked: Bool = false) {
        self.type = type
        self.title = title
        self.subtitle = subtitle
        self.clientName = clientName
        self.detail = detail
        self.isCycleUnlocked = isCycleUnlocked
        self.timestamp = Date()
    }
}

@MainActor
class SupabaseManager: ObservableObject {
    static let shared = SupabaseManager()
    
    private(set) var client: SupabaseClient
    @Published var isAuthenticated = false
    @Published var authErrorMessage: String?
    @Published var storeId: String?
    @Published var storeLogoUrl: String?
    @Published var storeName: String?
    @Published var staffId: String?
    @Published var staffName: String?
    @Published var staffRole: String?
    @Published var lastScanResult: ScanProcessResult?

    private static func makeClient() -> SupabaseClient {
        SupabaseClient(
            supabaseURL: Configuration.supabaseURL,
            supabaseKey: Configuration.supabaseAnonKey,
            options: SupabaseClientOptions(
                auth: SupabaseClientOptions.AuthOptions(
                    emitLocalSessionAsInitialSession: true
                )
            )
        )
    }

    private init() {
        self.client = Self.makeClient()
        Task {
            if await Configuration.refreshRemoteConfig() {
                self.client = Self.makeClient()
            }
        }
        Task {
            for await state in client.auth.authStateChanges {
                let hasSession = state.session != nil
                if hasSession {
                    do {
                        try await verifyAdminAndFetchStoreDetails()
                    } catch {
                        print("Error verificando admin en authStateChange: \(error)")
                    }
                } else {
                    await MainActor.run {
                        self.isAuthenticated = false
                        self.storeId = nil
                        self.storeLogoUrl = nil
                        self.storeName = nil
                        self.staffId = nil
                        self.staffName = nil
                        self.staffRole = nil
                        self.lastScanResult = nil
                    }
                }
            }
        }
    }
    
    // MARK: - Verificación Estricta de Administrador
    func verifyAdminAndFetchStoreDetails() async throws {
        let session = try await client.auth.session
        let userId = session.user.id
        let userEmail = session.user.email?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        
        // 1. Reclamar o verificar invitación vinculada al email autenticado si existe
        _ = try? await client.rpc("claim_staff_invitation").execute()
        
        struct StaffProfile: Decodable, Sendable {
            let id: String
            let email: String?
            let full_name: String?
            let role: String?
            let store_id: String?
        }
        
        // 2. Buscar por ID de usuario en staff_profiles
        let staffListById: [StaffProfile] = (try? await client
            .from("staff_profiles")
            .select("id, email, full_name, role, store_id")
            .eq("id", value: userId.uuidString)
            .limit(1)
            .execute()
            .value) ?? []
        
        var staff = staffListById.first
        
        // 3. Si no coincide por ID, buscar por email en staff_profiles
        if staff == nil, let email = userEmail, !email.isEmpty {
            let staffListByEmail: [StaffProfile] = (try? await client
                .from("staff_profiles")
                .select("id, email, full_name, role, store_id")
                .ilike("email", pattern: email)
                .limit(1)
                .execute()
                .value) ?? []
            
            if let matched = staffListByEmail.first {
                staff = matched
                // Vincular el ID de autenticación en staff_profiles
                if matched.id != userId.uuidString {
                    struct UpdateStaffIdPayload: Encodable, Sendable {
                        let id: String
                    }
                    _ = try? await client
                        .from("staff_profiles")
                        .update(UpdateStaffIdPayload(id: userId.uuidString))
                        .eq("email", value: email)
                        .execute()
                }
            }
        }
        
        // 4. VERIFICACIÓN ESTRICTA: Solo personal/administrador registrado en staff_profiles
        guard let validStaff = staff else {
            let emailDisplay = userEmail ?? "tu cuenta"
            let errorMsg = "Acceso denegado: Esta aplicación es exclusiva para administradores registrados. El correo '\(emailDisplay)' no está autorizado."
            
            await MainActor.run {
                self.isAuthenticated = false
                self.authErrorMessage = errorMsg
                self.storeId = nil
                self.storeName = nil
                self.staffId = nil
                self.staffName = nil
                self.staffRole = nil
            }
            
            // Cerrar la sesión no autorizada de inmediato
            try? await client.auth.signOut()
            
            throw NSError(
                domain: "ProductibotAuth",
                code: 403,
                userInfo: [NSLocalizedDescriptionKey: errorMsg]
            )
        }
        
        // 5. Usuario verificado como Administrador: Cargar tienda asignada
        let targetStoreId = validStaff.store_id ?? Configuration.storeId
        
        struct StoreProfile: Decodable, Sendable {
            let name: String?
            let logo_url: String?
        }
        
        let storeList: [StoreProfile] = (try? await client
            .from("stores")
            .select("name, logo_url")
            .eq("id", value: targetStoreId)
            .limit(1)
            .execute()
            .value) ?? []
        
        let store = storeList.first
        
        await MainActor.run {
            self.staffId = userId.uuidString
            self.staffName = validStaff.full_name ?? "Administrador"
            self.staffRole = validStaff.role ?? "admin"
            self.storeId = targetStoreId
            self.storeName = store?.name ?? "Top Scan"
            self.storeLogoUrl = store?.logo_url
            self.authErrorMessage = nil
            self.isAuthenticated = true
        }
    }
    
    func signOut() async throws {
        try await client.auth.signOut()
        await MainActor.run {
            isAuthenticated = false
            authErrorMessage = nil
            storeId = nil
            storeLogoUrl = nil
            storeName = nil
            staffId = nil
            staffName = nil
            staffRole = nil
            lastScanResult = nil
        }
    }
    
    // MARK: - Autenticación Social (Apple & Google)
    func signInWithApple(idToken: String, rawNonce: String, fullName: String? = nil) async throws {
        _ = try await client.auth.signInWithIdToken(
            credentials: OpenIDConnectCredentials(
                provider: .apple,
                idToken: idToken,
                nonce: rawNonce
            )
        )
        
        if let fullName = fullName, !fullName.isEmpty {
            _ = try? await client.auth.update(
                user: UserAttributes(data: ["full_name": .string(fullName)])
            )
        }
        
        try await verifyAdminAndFetchStoreDetails()
    }
    
    func signInWithGoogle() async throws {
        let redirectURL = URL(string: "productibot-scan://login-callback")!
        _ = try await client.auth.signInWithOAuth(
            provider: .google,
            redirectTo: redirectURL
        )
        try await verifyAdminAndFetchStoreDetails()
    }
    
    func handleOpenURL(_ url: URL) async {
        do {
            try await client.auth.session(from: url)
            try await verifyAdminAndFetchStoreDetails()
        } catch {
            print("Error en callback de autenticación: \(error)")
            await MainActor.run {
                self.authErrorMessage = error.localizedDescription
            }
        }
    }
    
    // MARK: - Procesamiento Inteligente de Códigos QR
    func processScannedCode(_ rawCode: String) async -> ScanProcessResult {
        guard let uuid = extractUUID(from: rawCode) else {
            return ScanProcessResult(
                type: .error,
                title: "Código No Válido",
                subtitle: "El formato del QR no corresponde a un ID reconocido."
            )
        }
        
        let activeStoreId = self.storeId ?? Configuration.storeId
        let currentStaffId = self.staffId
        
        // 1. Verificar si es un Cupón de Premio (coupons)
        do {
            struct CouponRecord: Decodable, Sendable {
                let id: String
                let profile_id: String
                let store_id: String?
                let reward_description: String
                let status: String
                let expires_at: String?
                let schedule_type: String?
                let days_of_week: String?
                let start_time: String?
                let end_time: String?

                enum CodingKeys: String, CodingKey {
                    case id, profile_id, store_id, reward_description, status, expires_at
                    case schedule_type, days_of_week, start_time, end_time
                }

                init(from decoder: Decoder) throws {
                    let c = try decoder.container(keyedBy: CodingKeys.self)
                    id = try c.decode(String.self, forKey: .id)
                    profile_id = try c.decode(String.self, forKey: .profile_id)
                    store_id = try c.decodeIfPresent(String.self, forKey: .store_id)
                    reward_description = try c.decode(String.self, forKey: .reward_description)
                    status = try c.decode(String.self, forKey: .status)
                    expires_at = try c.decodeIfPresent(String.self, forKey: .expires_at)
                    schedule_type = try c.decodeIfPresent(String.self, forKey: .schedule_type)
                    start_time = try c.decodeIfPresent(String.self, forKey: .start_time)
                    end_time = try c.decodeIfPresent(String.self, forKey: .end_time)
                    if let str = try? c.decodeIfPresent(String.self, forKey: .days_of_week) {
                        days_of_week = str
                    } else if let arr = try? c.decodeIfPresent([String].self, forKey: .days_of_week) {
                        days_of_week = arr.joined(separator: ",")
                    } else {
                        days_of_week = nil
                    }
                }
            }
            
            let coupons: [CouponRecord] = try await client
                .from("coupons")
                .select("id, profile_id, store_id, reward_description, status, expires_at, schedule_type, days_of_week, start_time, end_time")
                .eq("id", value: uuid)
                .limit(1)
                .execute()
                .value
            
            if let coupon = coupons.first {
                if let cStore = coupon.store_id, cStore != activeStoreId {
                    return ScanProcessResult(
                        type: .error,
                        title: "Sucursal Incorrecta",
                        subtitle: "Este cupón pertenece a otra sucursal y no puede canjearse aquí."
                    )
                }
                
                if coupon.status.lowercased() == "redeemed" {
                    return ScanProcessResult(
                        type: .error,
                        title: "Cupón Ya Canjeado",
                        subtitle: "Este cupón de premio ya fue canjeado con anterioridad."
                    )
                }

                if coupon.status.lowercased() == "expired" {
                    return ScanProcessResult(
                        type: .error,
                        title: "Cupón Expirado",
                        subtitle: "Este cupón ha sido marcado como expirado y no es válido para canje."
                    )
                }

                if coupon.status.lowercased() != "active" {
                    return ScanProcessResult(
                        type: .error,
                        title: "Cupón No Vigente",
                        subtitle: "Este cupón no está activo para canje (estado: \(coupon.status))."
                    )
                }

                if let expStr = coupon.expires_at, !expStr.isEmpty {
                    let isoFrac = ISO8601DateFormatter()
                    isoFrac.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
                    let isoPlain = ISO8601DateFormatter()
                    isoPlain.formatOptions = [.withInternetDateTime]

                    let expDate: Date? = isoFrac.date(from: expStr)
                        ?? isoPlain.date(from: expStr)
                        ?? {
                            let df = DateFormatter()
                            df.dateFormat = "yyyy-MM-dd"
                            guard let d = df.date(from: String(expStr.prefix(10))) else { return nil }
                            return Calendar.current.date(bySettingHour: 23, minute: 59, second: 59, of: d) ?? d
                        }()

                    if let expDate = expDate, Date() > expDate {
                        let dfDisplay = DateFormatter()
                        dfDisplay.dateFormat = "d 'de' MMMM"
                        dfDisplay.locale = Locale(identifier: "es_MX")
                        let dateText = dfDisplay.string(from: expDate)
                        return ScanProcessResult(
                            type: .error,
                            title: "Cupón Vencido",
                            subtitle: "Este cupón expiró el \(dateText) y no puede ser canjeado."
                        )
                    }
                }

                // Validar días y horario de vigencia (schedule_type, days_of_week, start_time, end_time)
                let cal = Calendar.current
                let nowDate = Date()
                let weekday = cal.component(.weekday, from: nowDate) // 1=Dom, 2=Lun, ..., 7=Sab

                if let sched = coupon.schedule_type?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
                    if sched == "weekend_only" && weekday != 1 && weekday != 7 {
                        return ScanProcessResult(
                            type: .error,
                            title: "Cupón No Vigente Hoy",
                            subtitle: "Este cupón solo es válido los fines de semana (sábado y domingo)."
                        )
                    }
                    if sched == "weekday_only" && (weekday == 1 || weekday == 7) {
                        return ScanProcessResult(
                            type: .error,
                            title: "Cupón No Vigente Hoy",
                            subtitle: "Este cupón solo es válido de lunes a viernes."
                        )
                    }
                }

                if let rawDaysStr = coupon.days_of_week, !rawDaysStr.isEmpty {
                    let rawDays = rawDaysStr.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                    if !rawDays.isEmpty && rawDays.count < 7 {
                        let dayNames = ["domingo", "lunes", "martes", "miercoles", "jueves", "viernes", "sabado"]
                        let todayName = dayNames[weekday - 1]
                        let normalizedDays = rawDays.map {
                            $0.lowercased().folding(options: .diacriticInsensitive, locale: .current)
                        }
                        if !normalizedDays.contains(todayName) {
                            return ScanProcessResult(
                                type: .error,
                                title: "Cupón No Vigente Hoy",
                                subtitle: "Este cupón solo aplica los días: \(rawDays.joined(separator: ", "))."
                            )
                        }
                    }
                }

                if let sStr = coupon.start_time, let eStr = coupon.end_time,
                   !sStr.isEmpty, !eStr.isEmpty {
                    let parseMin: (String) -> Int? = { str in
                        let parts = str.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ":")
                        guard parts.count >= 2, let h = Int(parts[0]), let m = Int(parts[1]),
                              (0...23).contains(h), (0...59).contains(m) else { return nil }
                        return h * 60 + m
                    }
                    if let startMin = parseMin(sStr), let endMin = parseMin(eStr) {
                        let nowMin = cal.component(.hour, from: nowDate) * 60 + cal.component(.minute, from: nowDate)
                        let isWithin = startMin <= endMin
                            ? (nowMin >= startMin && nowMin <= endMin)
                            : (nowMin >= startMin || nowMin <= endMin)
                        if !isWithin {
                            return ScanProcessResult(
                                type: .error,
                                title: "Cupón Fuera de Horario",
                                subtitle: "Este cupón solo es válido de \(String(sStr.prefix(5))) a \(String(eStr.prefix(5)))."
                            )
                        }
                    }
                }
                
                // Canjear cupón en base de datos
                let nowString = ISO8601DateFormatter().string(from: Date())
                struct UpdateCouponPayload: Encodable, Sendable {
                    let status: String
                    let redeemed_at: String
                    let redeemed_by: String?
                }
                
                try await client
                    .from("coupons")
                    .update(UpdateCouponPayload(status: "redeemed", redeemed_at: nowString, redeemed_by: currentStaffId))
                    .eq("id", value: coupon.id)
                    .execute()
                
                // Auto-asociar al cliente con la tienda para sumarlo a su base de clientes
                struct StoreProfileAutoLink: Encodable, Sendable {
                    let profile_id: String
                    let store_id: String
                    let visits: Int
                }
                _ = try? await client
                    .from("store_profiles")
                    .upsert(StoreProfileAutoLink(
                        profile_id: coupon.profile_id,
                        store_id: activeStoreId,
                        visits: 0
                    ), onConflict: "profile_id,store_id")
                    .execute()
                
                // Registrar movimiento en el libro mayor
                struct InsertTxPayload: Encodable, Sendable {
                    let store_id: String
                    let profile_id: String
                    let visits_change: Int
                    let description: String
                    let staff_id: String?
                }
                
                let cleanReward = coupon.reward_description.hasPrefix("Promo:")
                    ? coupon.reward_description.replacingOccurrences(of: "Promo: ", with: "")
                    : coupon.reward_description
                
                _ = try? await client
                    .from("loyalty_transactions")
                    .insert(InsertTxPayload(
                        store_id: activeStoreId,
                        profile_id: coupon.profile_id,
                        visits_change: 0,
                        description: "Canje Premio: \(cleanReward)",
                        staff_id: currentStaffId
                    ))
                    .execute()
                
                // Obtener nombre del cliente
                struct ProfileNameRecord: Decodable, Sendable {
                    let full_name: String?
                    let email: String?
                }
                let profiles: [ProfileNameRecord] = (try? await client
                    .from("profiles")
                    .select("full_name, email")
                    .eq("id", value: coupon.profile_id)
                    .limit(1)
                    .execute()
                    .value) ?? []
                
                let clientName = profiles.first?.full_name ?? profiles.first?.email ?? "Cliente"
                
                let result = ScanProcessResult(
                    type: .reward,
                    title: "¡Premio Canjeado!",
                    subtitle: cleanReward,
                    clientName: clientName,
                    detail: "Premio canjeado con éxito y registrado en el historial.",
                    isCycleUnlocked: false
                )
                self.lastScanResult = result
                return result
            }
        } catch {
            print("Error al verificar cupón: \(error)")
        }
        
        // 2. Verificar si es un Perfil de Cliente (profiles)
        do {
            struct ProfileRecord: Decodable, Sendable {
                let id: String
                let full_name: String?
                let email: String?
            }
            
            let profiles: [ProfileRecord] = try await client
                .from("profiles")
                .select("id, full_name, email")
                .eq("id", value: uuid)
                .limit(1)
                .execute()
                .value
            
            if let clientProf = profiles.first {
                let clientName = clientProf.full_name ?? clientProf.email ?? "Cliente"
                
                // Incrementar visitas / sellos vía RPC
                struct IncrementVisitsParams: Encodable, Sendable {
                    let p_profile_id: String
                    let p_store_id: String
                    let p_amount: Int
                }
                
                struct IncrementVisitsResponse: Decodable, Sendable {
                    let success: Bool?
                    let loyalty_type: String?
                    let visits: Int?
                    let stamps_current: Int?
                    let stamp_target: Int?
                    let stamp_cycles_completed: Int?
                    let cycle_unlocked: Bool?
                    let reward_title: String?
                }
                
                let rpcRes: IncrementVisitsResponse = try await client
                    .rpc("increment_visits", params: IncrementVisitsParams(
                        p_profile_id: clientProf.id,
                        p_store_id: activeStoreId,
                        p_amount: 1
                    ))
                    .execute()
                    .value
                
                // Registrar transacción en loyalty_transactions
                struct InsertTxPayload: Encodable, Sendable {
                    let store_id: String
                    let profile_id: String
                    let visits_change: Int
                    let description: String
                    let staff_id: String?
                }
                
                _ = try? await client
                    .from("loyalty_transactions")
                    .insert(InsertTxPayload(
                        store_id: activeStoreId,
                        profile_id: clientProf.id,
                        visits_change: 1,
                        description: "Visita Registrada",
                        staff_id: currentStaffId
                    ))
                    .execute()
                
                let isCycleUnlocked = rpcRes.cycle_unlocked ?? false
                let currentStamps = rpcRes.stamps_current ?? rpcRes.visits ?? 1
                let targetStamps = rpcRes.stamp_target ?? 10
                let rewardTitle = rpcRes.reward_title ?? "1 Recompensa Especial"
                
                let result: ScanProcessResult
                if isCycleUnlocked {
                    result = ScanProcessResult(
                        type: .reward,
                        title: "🎉 ¡Tarjeta Completada!",
                        subtitle: "¡Desbloqueó: \(rewardTitle)!",
                        clientName: clientName,
                        detail: "Se generó su cupón de premio automáticamente.",
                        isCycleUnlocked: true
                    )
                } else {
                    result = ScanProcessResult(
                        type: .visit,
                        title: "⭐ ¡Visita Registrada!",
                        subtitle: "\(currentStamps) de \(targetStamps) sellos acumulados",
                        clientName: clientName,
                        detail: "+1 Sello añadido a su tarjeta de lealtad.",
                        isCycleUnlocked: false
                    )
                }
                
                self.lastScanResult = result
                return result
            }
        } catch {
            print("Error al verificar cliente: \(error)")
        }
        
        // 3. Si no coincide con cupón ni con cliente
        let notFound = ScanProcessResult(
            type: .error,
            title: "Código No Reconocido",
            subtitle: "El código no pertenece a ningún cliente o cupón activo en el sistema."
        )
        return notFound
    }
    
    private func extractUUID(from text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let pattern = "[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"
        if let regex = try? NSRegularExpression(pattern: pattern) {
            let nsString = trimmed as NSString
            let results = regex.matches(in: trimmed, range: NSRange(location: 0, length: nsString.length))
            if let match = results.first {
                return nsString.substring(with: match.range).lowercased()
            }
        }
        return nil
    }
}


// MARK: - Promociones Top (Admin en Scan iOS)
struct ScanPromotionTop: Identifiable, Codable, Sendable {
    let id: String
    let store_id: String
    let title: String
    let description: String?
    let discount_type: String?
    let discount_value: Double?
    let original_price: Double?
    let promo_price: Double?
    let badge: String?
    let terms: String?
    let coupon_code: String?
    let image_url: String?
    let video_url: String?
    let media_type: String?
    let schedule_type: String?
    let days_of_week: [String]?
    let start_time: String?
    let end_time: String?
    let valid_until: String?
    let is_active: Bool?
    let created_at: String?
}

struct CreateScanPromotionPayload: Encodable, Sendable {
    let store_id: String
    let title: String
    let description: String?
    let discount_type: String
    let original_price: Double?
    let promo_price: Double?
    let badge: String?
    let terms: String
    let coupon_code: String?
    let image_url: String?
    let video_url: String?
    let media_type: String?
    let schedule_type: String
    let days_of_week: [String]
    let start_time: String?
    let end_time: String?
    let valid_until: String?
    let is_featured: Bool
    let is_active: Bool
}

extension SupabaseManager {
    func fetchStorePromotions() async throws -> [ScanPromotionTop] {
        guard let sId = storeId, !sId.isEmpty else { return [] }
        let rows: [ScanPromotionTop] = try await client
            .from("promotions_top")
            .select()
            .eq("store_id", value: sId)
            .order("created_at", ascending: false)
            .execute()
            .value
        return rows
    }

    func uploadPromoMedia(data: Data, fileExtension: String, contentType: String) async throws -> String {
        let fileName = "promo_top_\(Int(Date().timeIntervalSince1970 * 1000))_\(UUID().uuidString.prefix(6)).\(fileExtension)"
        try await client.storage
            .from("product-images")
            .upload(fileName, data: data, options: FileOptions(cacheControl: "31536000", contentType: contentType))
        let publicURL = try client.storage
            .from("product-images")
            .getPublicURL(path: fileName)
        return publicURL.absoluteString
    }

    func createStorePromotion(
        title: String,
        description: String?,
        discountType: String,
        originalPrice: Double?,
        promoPrice: Double?,
        badge: String?,
        terms: String,
        claimLimitType: String,
        couponCode: String?,
        imageUrl: String? = nil,
        videoUrl: String? = nil,
        mediaType: String? = "image",
        scheduleType: String,
        daysOfWeek: [String],
        startTime: String?,
        endTime: String?,
        validUntil: String?
    ) async throws {
        guard let sId = storeId, !sId.isEmpty else {
            throw NSError(domain: "TopScan", code: 400, userInfo: [NSLocalizedDescriptionKey: "No se encontró el negocio activo."])
        }

        let existing = try await fetchStorePromotions()
        if existing.count >= 7 {
            throw NSError(domain: "TopScan", code: 400, userInfo: [NSLocalizedDescriptionKey: "Límite máximo de 7 promociones alcanzado para este negocio."])
        }

        let limitNotice = claimLimitType == "once_per_client"
            ? "Límite: 1 cupón por cliente."
            : "Canje ilimitado: 1 cupón por visita."
        let cleanTerms = terms
            .replacingOccurrences(of: "Límite: 1 cupón por cliente.", with: "")
            .replacingOccurrences(of: "Canje ilimitado: 1 cupón por visita.", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let computedTerms = cleanTerms.isEmpty ? limitNotice : "\(cleanTerms) • \(limitNotice)"

        let payload = CreateScanPromotionPayload(
            store_id: sId,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            description: description?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? description?.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            discount_type: discountType,
            original_price: originalPrice,
            promo_price: promoPrice,
            badge: badge?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? badge?.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            terms: computedTerms,
            coupon_code: couponCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().isEmpty == false ? couponCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() : nil,
            image_url: imageUrl,
            video_url: videoUrl,
            media_type: mediaType,
            schedule_type: scheduleType,
            days_of_week: (scheduleType == "days_of_week" || scheduleType == "hours") ? daysOfWeek : [],
            start_time: scheduleType == "hours" ? startTime : nil,
            end_time: scheduleType == "hours" ? endTime : nil,
            valid_until: validUntil,
            is_featured: false,
            is_active: true
        )

        try await client
            .from("promotions_top")
            .insert(payload)
            .execute()
    }

    func updateStorePromotion(
        id: String,
        title: String,
        description: String?,
        discountType: String,
        originalPrice: Double?,
        promoPrice: Double?,
        badge: String?,
        terms: String,
        claimLimitType: String,
        couponCode: String?,
        imageUrl: String? = nil,
        videoUrl: String? = nil,
        mediaType: String? = "image",
        scheduleType: String,
        daysOfWeek: [String],
        startTime: String?,
        endTime: String?,
        validUntil: String?
    ) async throws {
        guard let sId = storeId, !sId.isEmpty else { return }

        let limitNotice = claimLimitType == "once_per_client"
            ? "Límite: 1 cupón por cliente."
            : "Canje ilimitado: 1 cupón por visita."
        let cleanTerms = terms
            .replacingOccurrences(of: "Límite: 1 cupón por cliente.", with: "")
            .replacingOccurrences(of: "Canje ilimitado: 1 cupón por visita.", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let computedTerms = cleanTerms.isEmpty ? limitNotice : "\(cleanTerms) • \(limitNotice)"

        let payload = CreateScanPromotionPayload(
            store_id: sId,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            description: description?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? description?.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            discount_type: discountType,
            original_price: originalPrice,
            promo_price: promoPrice,
            badge: badge?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? badge?.trimmingCharacters(in: .whitespacesAndNewlines) : nil,
            terms: computedTerms,
            coupon_code: couponCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().isEmpty == false ? couponCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() : nil,
            image_url: imageUrl,
            video_url: videoUrl,
            media_type: mediaType,
            schedule_type: scheduleType,
            days_of_week: (scheduleType == "days_of_week" || scheduleType == "hours") ? daysOfWeek : [],
            start_time: scheduleType == "hours" ? startTime : nil,
            end_time: scheduleType == "hours" ? endTime : nil,
            valid_until: validUntil,
            is_featured: false,
            is_active: true
        )

        try await client
            .from("promotions_top")
            .update(payload)
            .eq("id", value: id)
            .execute()
    }

    func togglePromotionActive(id: String, isActive: Bool) async throws {
        try await client
            .from("promotions_top")
            .update(["is_active": isActive])
            .eq("id", value: id)
            .execute()
    }

    func deletePromotion(id: String) async throws {
        try await client
            .from("promotions_top")
            .delete()
            .eq("id", value: id)
            .execute()
    }
}
