import SwiftUI
import PhotosUI

struct DashboardView: View {
    @ObservedObject private var supabase = SupabaseManager.shared
    
    @State private var isScannerPresented = false
    @State private var isPromotionsPresented = false
    @State private var isLoggingOut = false
    @State private var showLogoutConfirm = false
    @State private var isHoveringScan = false
    
    var body: some View {
        ZStack {
            // Fondo Uber Pure Black
            Color.black.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // MARK: - Barra Superior Uber Merchant Style
                headerView
                    .padding(.horizontal, 20)
                    .padding(.top, 14)
                    .padding(.bottom, 16)
                
                Divider()
                    .background(Color(white: 0.16))
                
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 24) {
                        // MARK: - Barra de Estado (En Línea)
                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color(red: 0.02, green: 0.76, blue: 0.40)) // Uber Green #06C167
                                .frame(width: 8, height: 8)
                            
                            Text("TERMINAL EN LÍNEA")
                                .font(.system(size: 11, weight: .heavy))
                                .tracking(1.0)
                                .foregroundColor(Color(red: 0.02, green: 0.76, blue: 0.40))
                            
                            Spacer()
                            
                            Text("Cámara lista")
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(Color(white: 0.5))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .background(Color(white: 0.08))
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color(white: 0.16), lineWidth: 1)
                        )
                        .padding(.horizontal, 20)
                        .padding(.top, 20)
                        
                        // MARK: - Tarjeta Central Hero de Escaneo (Uber Style)
                        Button(action: {
                            let impact = UIImpactFeedbackGenerator(style: .medium)
                            impact.impactOccurred()
                            isScannerPresented = true
                        }) {
                            VStack(spacing: 20) {
                                ZStack {
                                    Circle()
                                        .fill(Color.white)
                                        .frame(width: 90, height: 90)
                                        .shadow(color: Color.white.opacity(0.15), radius: 16)
                                    
                                    Image(systemName: "qrcode.viewfinder")
                                        .font(.system(size: 46, weight: .medium))
                                        .foregroundColor(.black)
                                }
                                
                                VStack(spacing: 6) {
                                    Text("Escanear Código")
                                        .font(.system(size: 22, weight: .bold))
                                        .foregroundColor(.white)
                                        .tracking(-0.4)
                                    
                                    Text("Toca aquí para abrir la cámara y registrar visitas o cupones de Apple y Google Wallet")
                                        .font(.system(size: 13, weight: .regular))
                                        .foregroundColor(Color(white: 0.6))
                                        .multilineTextAlignment(.center)
                                        .padding(.horizontal, 16)
                                }
                                
                                // Botón interior Uber
                                HStack(spacing: 8) {
                                    Text("ABRIR ESCÁNER")
                                        .font(.system(size: 13, weight: .bold))
                                        .tracking(0.6)
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 12, weight: .bold))
                                }
                                .foregroundColor(.black)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                                .background(Color.white)
                                .clipShape(Capsule())
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 32)
                            .background(Color(white: 0.09))
                            .cornerRadius(20)
                            .overlay(
                                RoundedRectangle(cornerRadius: 20)
                                    .stroke(Color(white: 0.20), lineWidth: 1)
                            )
                        }
                        .buttonStyle(UberPressStyle())
                        .padding(.horizontal, 20)
                        
                        // MARK: - Botón Promociones Top (Solo Admin / SuperAdmin)
                        if let role = supabase.staffRole?.lowercased(), role == "admin" || role == "superadmin" {
                            Button(action: {
                                let impact = UIImpactFeedbackGenerator(style: .light)
                                impact.impactOccurred()
                                isPromotionsPresented = true
                            }) {
                                HStack(spacing: 14) {
                                    ZStack {
                                        RoundedRectangle(cornerRadius: 12)
                                            .fill(Color(red: 0.92, green: 0.16, blue: 0.16).opacity(0.18))
                                            .frame(width: 46, height: 46)
                                        Image(systemName: "tag.fill")
                                            .font(.system(size: 20, weight: .bold))
                                            .foregroundColor(Color(red: 0.92, green: 0.16, blue: 0.16))
                                    }
                                    
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text("Promociones Top")
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundColor(.white)
                                        Text("Crea y administra ofertas de tu negocio en tarjetatop.com")
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundColor(Color(white: 0.55))
                                            .lineLimit(2)
                                    }
                                    
                                    Spacer()
                                    
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 14, weight: .bold))
                                        .foregroundColor(Color(white: 0.45))
                                }
                                .padding(16)
                                .background(Color(white: 0.09))
                                .cornerRadius(16)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color(white: 0.18), lineWidth: 1)
                                )
                            }
                            .buttonStyle(UberPressStyle())
                            .padding(.horizontal, 20)
                        }
                        
                        // MARK: - Actividad Reciente (Uber Card Style)
                        VStack(alignment: .leading, spacing: 12) {
                            Text("ÚLTIMO MOVIMIENTO")
                                .font(.system(size: 11, weight: .bold))
                                .tracking(0.8)
                                .foregroundColor(Color(white: 0.5))
                                .padding(.horizontal, 20)
                            
                            if let lastScan = supabase.lastScanResult {
                                recentScanUberCard(result: lastScan)
                                    .padding(.horizontal, 20)
                                    .transition(.opacity.combined(with: .move(edge: .bottom)))
                            } else {
                                emptyActivityCard
                                    .padding(.horizontal, 20)
                            }
                        }
                        .padding(.bottom, 30)
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $isScannerPresented) {
            ScanQRView()
        }
        .sheet(isPresented: $isPromotionsPresented) {
            PromotionsTopSheetView()
        }
        .confirmationDialog(
            "¿Deseas cerrar sesión?",
            isPresented: $showLogoutConfirm,
            titleVisibility: .visible
        ) {
            Button("Cerrar Sesión", role: .destructive) {
                logout()
            }
            Button("Cancelar", role: .cancel) {}
        }
        .preferredColorScheme(.dark)
    }
    
    // MARK: - Header Uber Style
    private var headerView: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text(supabase.storeName ?? "Top Scan")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    
                    Text("v1.0.1")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(white: 0.6))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color(white: 0.16))
                        .clipShape(Capsule())
                }
                
                HStack(spacing: 6) {
                    if let staff = supabase.staffName {
                        Text(staff)
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color(white: 0.7))
                    } else {
                        Text("Terminal de Caja")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color(white: 0.55))
                    }
                    
                    if let role = supabase.staffRole {
                        Text("• \(role.capitalized)")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(Color(white: 0.45))
                    }
                }
            }
            
            Spacer()
            
            // Botón Salir Uber Style
            Button(action: {
                showLogoutConfirm = true
            }) {
                if isLoggingOut {
                    ProgressView()
                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        .frame(width: 36, height: 36)
                } else {
                    HStack(spacing: 6) {
                        Image(systemName: "rectangle.portrait.and.arrow.right")
                            .font(.system(size: 12, weight: .bold))
                        Text("Salir")
                            .font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(white: 0.14))
                    .clipShape(Capsule())
                    .overlay(
                        Capsule()
                            .stroke(Color(white: 0.25), lineWidth: 1)
                    )
                }
            }
            .disabled(isLoggingOut)
        }
    }
    
    // MARK: - Tarjeta de Último Escaneo Uber
    private func recentScanUberCard(result: ScanProcessResult) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(badgeBg(result.type))
                    .frame(width: 44, height: 44)
                
                Image(systemName: badgeIcon(result.type))
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(badgeColor(result.type))
            }
            
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(result.title)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(.white)
                    
                    Spacer()
                    
                    Text("Hace un momento")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(Color(white: 0.45))
                }
                
                if let name = result.clientName {
                    Text(name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color(white: 0.85))
                }
                
                Text(result.subtitle)
                    .font(.system(size: 12))
                    .foregroundColor(Color(white: 0.6))
                    .lineLimit(1)
            }
        }
        .padding(16)
        .background(Color(white: 0.08))
        .cornerRadius(14)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color(white: 0.18), lineWidth: 1)
        )
    }
    
    // MARK: - Empty State
    private var emptyActivityCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(Color(white: 0.12))
                    .frame(width: 42, height: 42)
                
                Image(systemName: "clock")
                    .font(.system(size: 18))
                    .foregroundColor(Color(white: 0.4))
            }
            
            VStack(alignment: .leading, spacing: 3) {
                Text("Sin escaneos recientes")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Color(white: 0.7))
                
                Text("Los registros del turno aparecerán aquí")
                    .font(.system(size: 12))
                    .foregroundColor(Color(white: 0.4))
            }
            
            Spacer()
        }
        .padding(16)
        .background(Color(white: 0.06))
        .cornerRadius(14)
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .stroke(Color(white: 0.12), lineWidth: 1)
        )
    }
    
    // MARK: - Helpers
    private func logout() {
        isLoggingOut = true
        Task {
            do {
                try await SupabaseManager.shared.signOut()
            } catch {
                await MainActor.run {
                    isLoggingOut = false
                }
            }
        }
    }
    
    private func badgeIcon(_ type: ScanResultType) -> String {
        switch type {
        case .visit: return "checkmark"
        case .reward: return "gift.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }
    
    private func badgeColor(_ type: ScanResultType) -> Color {
        switch type {
        case .visit: return Color(red: 0.02, green: 0.76, blue: 0.40) // Uber Green
        case .reward: return Color(red: 1.0, green: 0.75, blue: 0.26) // Gold
        case .error: return Color(red: 0.95, green: 0.25, blue: 0.25) // Red
        }
    }
    
    private func badgeBg(_ type: ScanResultType) -> Color {
        switch type {
        case .visit: return Color(red: 0.02, green: 0.76, blue: 0.40).opacity(0.18)
        case .reward: return Color(red: 1.0, green: 0.75, blue: 0.26).opacity(0.18)
        case .error: return Color(red: 0.95, green: 0.25, blue: 0.25).opacity(0.18)
        }
    }
}

// MARK: - Efecto Uber Press Feedback
struct UberPressStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyle.Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .opacity(configuration.isPressed ? 0.9 : 1.0)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}


// MARK: - Gestión de Promociones Top (Admin en Scan iOS)
struct PromotionsTopSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var supabase = SupabaseManager.shared

    @State private var promotions: [ScanPromotionTop] = []
    @State private var isLoading = true
    @State private var errorMsg: String?
    @State private var showCreateSheet = false
    @State private var editingPromo: ScanPromotionTop?
    @State private var promoToDelete: ScanPromotionTop?

    var body: some View {
        NavigationView {
            ZStack {
                Color.black.ignoresSafeArea()

                if isLoading {
                    ProgressView("Cargando promociones...")
                        .tint(.white)
                        .foregroundColor(.white)
                } else if let err = errorMsg {
                    VStack(spacing: 12) {
                        Text(err)
                            .font(.subheadline)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.center)
                        Button("Reintentar") {
                            Task { await loadPromos() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()
                } else if promotions.isEmpty {
                    VStack(spacing: 14) {
                        Image(systemName: "tag.slash")
                            .font(.system(size: 40))
                            .foregroundColor(.gray)
                        Text("Sin promociones activas")
                            .font(.headline)
                            .foregroundColor(.white)
                        Text("Crea tu primera promoción para aparecer en tarjetatop.com")
                            .font(.caption)
                            .foregroundColor(.gray)
                            .multilineTextAlignment(.center)
                        Button("+ Nueva Promoción") {
                            showCreateSheet = true
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(red: 0.92, green: 0.16, blue: 0.16))
                    }
                    .padding()
                } else {
                    List {
                        ForEach(promotions) { promo in
                            HStack(alignment: .top, spacing: 12) {
                                // Miniatura de la promoción
                                ZStack(alignment: .bottomTrailing) {
                                    if let imgStr = promo.image_url, let imgURL = URL(string: imgStr) {
                                        AsyncImage(url: imgURL) { phase in
                                            switch phase {
                                            case .success(let image):
                                                image
                                                    .resizable()
                                                    .scaledToFill()
                                            default:
                                                Color(white: 0.16)
                                            }
                                        }
                                        .frame(width: 58, height: 58)
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                    } else {
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color(white: 0.15))
                                            .frame(width: 58, height: 58)
                                            .overlay(
                                                Image(systemName: (promo.video_url?.isEmpty == false) ? "video.fill" : "tag.fill")
                                                    .foregroundColor(Color(white: 0.5))
                                            )
                                    }

                                    if let vid = promo.video_url, !vid.isEmpty {
                                        Image(systemName: "play.circle.fill")
                                            .font(.system(size: 16))
                                            .foregroundColor(.white)
                                            .background(Color.black.opacity(0.6).clipShape(Circle()))
                                            .padding(3)
                                    }
                                }

                                VStack(alignment: .leading, spacing: 6) {
                                    HStack(spacing: 6) {
                                        if let badge = promo.badge, !badge.isEmpty {
                                            Text(badge)
                                                .font(.system(size: 10, weight: .black))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(Color(red: 0.92, green: 0.16, blue: 0.16))
                                                .cornerRadius(4)
                                        }
                                        Spacer()
                                        Text((promo.is_active ?? true) ? "● Activa" : "○ Pausada")
                                            .font(.system(size: 11, weight: .bold))
                                            .foregroundColor((promo.is_active ?? true) ? Color(red: 0.02, green: 0.76, blue: 0.40) : .gray)
                                    }

                                    Text(promo.title)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(.white)
                                        .lineLimit(2)

                                    if let desc = promo.description, !desc.isEmpty {
                                        Text(desc)
                                            .font(.caption)
                                            .foregroundColor(Color(white: 0.65))
                                            .lineLimit(2)
                                    }

                                    HStack(spacing: 8) {
                                        Button {
                                            editingPromo = promo
                                        } label: {
                                            Label("Editar", systemImage: "pencil")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(.white)
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 5)
                                                .background(Color(white: 0.20))
                                                .cornerRadius(8)
                                        }
                                        .buttonStyle(.plain)

                                        let active = promo.is_active ?? true
                                        Button {
                                            Task {
                                                try? await supabase.togglePromotionActive(id: promo.id, isActive: !active)
                                                await loadPromos()
                                            }
                                        } label: {
                                            Label(active ? "Pausar" : "Activar", systemImage: active ? "pause.circle.fill" : "play.circle.fill")
                                                .font(.system(size: 11, weight: .bold))
                                                .foregroundColor(active ? .orange : Color(red: 0.02, green: 0.76, blue: 0.40))
                                                .padding(.horizontal, 9)
                                                .padding(.vertical, 5)
                                                .background((active ? Color.orange : Color(red: 0.02, green: 0.76, blue: 0.40)).opacity(0.16))
                                                .cornerRadius(8)
                                        }
                                        .buttonStyle(.plain)

                                        Spacer()

                                        Button {
                                            promoToDelete = promo
                                        } label: {
                                            Image(systemName: "trash.fill")
                                                .font(.system(size: 12, weight: .bold))
                                                .foregroundColor(.red)
                                                .padding(6)
                                                .background(Color.red.opacity(0.15))
                                                .cornerRadius(8)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                    .padding(.top, 2)
                                }
                            }
                            .padding(.vertical, 6)
                            .listRowBackground(Color(white: 0.09))
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .navigationTitle("Promociones Top (\(promotions.count)/7)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cerrar") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(action: { showCreateSheet = true }) {
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundColor(Color(red: 0.92, green: 0.16, blue: 0.16))
                    }
                    .disabled(promotions.count >= 7)
                }
            }
            .sheet(isPresented: $showCreateSheet) {
                CreatePromotionSheetView {
                    Task { await loadPromos() }
                }
            }
            .sheet(item: $editingPromo) { promo in
                CreatePromotionSheetView(editingPromo: promo) {
                    Task { await loadPromos() }
                }
            }
            .task {
                await loadPromos()
            }
            .alert(
                "¿Eliminar promoción?",
                isPresented: Binding(
                    get: { promoToDelete != nil },
                    set: { if !$0 { promoToDelete = nil } }
                ),
                presenting: promoToDelete
            ) { promo in
                Button("Eliminar", role: .destructive) {
                    Task {
                        try? await supabase.deletePromotion(id: promo.id)
                        promoToDelete = nil
                        await loadPromos()
                    }
                }
                Button("Cancelar", role: .cancel) {
                    promoToDelete = nil
                }
            } message: { promo in
                Text("¿En verdad deseas eliminar \"\(promo.title)\"? Esta acción no se puede deshacer.")
            }
        }
        .preferredColorScheme(.dark)
    }

    private func loadPromos() async {
        isLoading = true
        errorMsg = nil
        do {
            promotions = try await supabase.fetchStorePromotions()
        } catch {
            errorMsg = error.localizedDescription
        }
        isLoading = false
    }
}

struct CreatePromotionSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var supabase = SupabaseManager.shared
    var editingPromo: ScanPromotionTop? = nil
    var onCreated: () -> Void

    @State private var title = ""
    @State private var description = ""
    @State private var discountType = "percentage"
    @State private var badge = "20% OFF"
    @State private var originalPriceText = ""
    @State private var promoPriceText = ""
    @State private var claimLimitType = "once_per_client"
    @State private var scheduleType = "all_time"
    @State private var selectedDays: Set<String> = []
    @State private var startTime = "14:00"
    @State private var endTime = "18:00"
    @State private var isPermanent = true
    @State private var validUntilDate = Date().addingTimeInterval(15 * 86400)
    @State private var couponCode = "TOP-\(Int.random(in: 1000...9999))"
    @State private var terms = "Válido presentando tu cupón digital en el establecimiento."
    @State private var selectedPickerItem: PhotosPickerItem?
    @State private var selectedMediaData: Data?
    @State private var selectedMediaIsVideo = false
    @State private var selectedPreviewImage: UIImage?

    @State private var isSaving = false
    @State private var errorMsg: String?

    private let allDays: [(id: String, label: String)] = [
        ("lunes", "Lun"), ("martes", "Mar"), ("miercoles", "Mié"),
        ("jueves", "Jue"), ("viernes", "Vie"), ("sabado", "Sáb"), ("domingo", "Dom")
    ]

    var body: some View {
        NavigationView {
            Form {
                Section("1. Información Principal") {
                    TextField("Título (ej. 2x1 en Chilaquiles)", text: $title)
                    TextField("Descripción (opcional)", text: $description)
                }

                Section("2. Beneficio y Precios") {
                    Picker("Tipo", selection: $discountType) {
                        Text("% Descuento").tag("percentage")
                        Text("$ Descuento").tag("fixed_amount")
                        Text("2x1 / 3x2").tag("2x1")
                        Text("Cortesía / Gratis").tag("courtesy")
                        Text("Precio Especial").tag("special")
                    }
                    .onChange(of: discountType) { newVal in
                        switch newVal {
                        case "percentage": badge = "20% OFF"
                        case "fixed_amount": badge = "$50 OFF"
                        case "2x1": badge = "2x1"
                        case "courtesy": badge = "GRATIS"
                        default: badge = "ESPECIAL"
                        }
                    }

                    TextField("Badge (ej. 20% OFF)", text: $badge)
                    TextField("Precio Original (opcional)", text: $originalPriceText)
                        .keyboardType(.decimalPad)
                    TextField("Precio Promo (opcional)", text: $promoPriceText)
                        .keyboardType(.decimalPad)
                }

                Section("3. Límite de Canjes por Cliente") {
                    Picker("Límite", selection: $claimLimitType) {
                        Text("👤 1 Cupón por Cliente").tag("once_per_client")
                        Text("🔄 Canje Ilimitado (1 x visita)").tag("unlimited")
                    }
                    .pickerStyle(.segmented)
                }

                Section("4. Temporalidad y Vigencia") {
                    Picker("Modalidad", selection: $scheduleType) {
                        Text("Siempre Activa").tag("all_time")
                        Text("Por Horario").tag("hours")
                        Text("Por Día").tag("days_of_week")
                    }

                    if scheduleType == "hours" {
                        TextField("Hora inicio (ej. 14:00)", text: $startTime)
                        TextField("Hora fin (ej. 18:00)", text: $endTime)
                    }

                    if scheduleType == "days_of_week" || scheduleType == "hours" {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 6) {
                                ForEach(allDays, id: \.id) { day in
                                    let isSel = selectedDays.contains(day.id)
                                    Button(day.label) {
                                        if isSel { selectedDays.remove(day.id) }
                                        else { selectedDays.insert(day.id) }
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(isSel ? Color(red: 0.92, green: 0.16, blue: 0.16) : .gray)
                                }
                            }
                        }
                    }

                    Toggle("Permanente (Sin fecha límite)", isOn: $isPermanent)
                    if !isPermanent {
                        DatePicker("Válida hasta", selection: $validUntilDate, in: Date()..., displayedComponents: .date)
                    }
                }

                Section("5. Multimedia (Foto o Video)") {
                    PhotosPicker(
                        selection: $selectedPickerItem,
                        matching: .any(of: [.images, .videos]),
                        photoLibrary: .shared()
                    ) {
                        HStack {
                            Image(systemName: selectedMediaData == nil ? "photo.on.rectangle.angled" : "checkmark.circle.fill")
                                .foregroundColor(selectedMediaData == nil ? Color(red: 0.92, green: 0.16, blue: 0.16) : .green)
                            Text(selectedMediaData == nil ? "Seleccionar Foto o Video" : (selectedMediaIsVideo ? "Video listo para subir" : "Foto lista para subir"))
                                .fontWeight(.semibold)
                        }
                    }
                    .onChange(of: selectedPickerItem) { newItem in
                        guard let newItem else { return }
                        Task {
                            if let data = try? await newItem.loadTransferable(type: Data.self) {
                                let isVid = newItem.supportedContentTypes.contains { $0.conforms(to: .movie) || $0.conforms(to: .video) }
                                await MainActor.run {
                                    selectedMediaData = data
                                    selectedMediaIsVideo = isVid
                                    selectedPreviewImage = isVid ? nil : UIImage(data: data)
                                }
                            }
                        }
                    }

                    if let preview = selectedPreviewImage {
                        Image(uiImage: preview)
                            .resizable()
                            .scaledToFill()
                            .frame(height: 140)
                            .frame(maxWidth: .infinity)
                            .clipped()
                            .cornerRadius(10)
                    }
                }

                Section("6. Cupón y Términos") {
                    TextField("Código de Cupón", text: $couponCode)
                        .textInputAutocapitalization(.characters)
                    TextField("Términos y condiciones", text: $terms)
                }

                if let err = errorMsg {
                    Section {
                        Text(err)
                            .foregroundColor(.red)
                            .font(.caption)
                    }
                }
            }
            .navigationTitle(editingPromo == nil ? "Nueva Promoción" : "Editar Promoción")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                guard let p = editingPromo, title.isEmpty else { return }
                title = p.title
                description = p.description ?? ""
                discountType = p.discount_type ?? "percentage"
                badge = p.badge ?? ""
                if let op = p.original_price { originalPriceText = String(format: "%.0f", op) }
                if let pp = p.promo_price { promoPriceText = String(format: "%.0f", pp) }
                let tLower = (p.terms ?? "").lowercased()
                claimLimitType = (tLower.contains("ilimitado") || tLower.contains("unlimited")) ? "unlimited" : "once_per_client"
                scheduleType = p.schedule_type ?? "all_time"
                selectedDays = Set(p.days_of_week ?? [])
                startTime = p.start_time ?? "14:00"
                endTime = p.end_time ?? "18:00"
                isPermanent = (p.valid_until == nil || p.valid_until?.isEmpty == true)
                couponCode = p.coupon_code ?? ""
                terms = p.terms ?? "Válido presentando tu cupón digital en el establecimiento."
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(isSaving ? "Guardando..." : "Publicar") {
                        Task { await savePromo() }
                    }
                    .disabled(isSaving || title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .fontWeight(.bold)
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func savePromo() async {
        isSaving = true
        errorMsg = nil
        do {
            let isoDate: String?
            if isPermanent {
                isoDate = nil
            } else {
                let cal = Calendar.current
                let endOfDay = cal.date(bySettingHour: 23, minute: 59, second: 59, of: validUntilDate) ?? validUntilDate
                isoDate = ISO8601DateFormatter().string(from: endOfDay)
            }

            var uploadedImageUrl: String? = editingPromo?.image_url
            var uploadedVideoUrl: String? = editingPromo?.video_url
            var finalMediaType = editingPromo?.media_type ?? "image"

            if let mediaData = selectedMediaData {
                if selectedMediaIsVideo {
                    finalMediaType = "video"
                    uploadedVideoUrl = try await supabase.uploadPromoMedia(data: mediaData, fileExtension: "mp4", contentType: "video/mp4")
                } else {
                    finalMediaType = "image"
                    let jpgData = UIImage(data: mediaData)?.jpegData(compressionQuality: 0.82) ?? mediaData
                    uploadedImageUrl = try await supabase.uploadPromoMedia(data: jpgData, fileExtension: "jpg", contentType: "image/jpeg")
                }
            }

            if let existing = editingPromo {
                try await supabase.updateStorePromotion(
                    id: existing.id,
                    title: title,
                    description: description,
                    discountType: discountType,
                    originalPrice: Double(originalPriceText),
                    promoPrice: Double(promoPriceText),
                    badge: badge,
                    terms: terms,
                    claimLimitType: claimLimitType,
                    couponCode: couponCode,
                    imageUrl: uploadedImageUrl,
                    videoUrl: uploadedVideoUrl,
                    mediaType: finalMediaType,
                    scheduleType: scheduleType,
                    daysOfWeek: Array(selectedDays),
                    startTime: startTime,
                    endTime: endTime,
                    validUntil: isoDate
                )
            } else {
                try await supabase.createStorePromotion(
                    title: title,
                    description: description,
                    discountType: discountType,
                    originalPrice: Double(originalPriceText),
                    promoPrice: Double(promoPriceText),
                    badge: badge,
                    terms: terms,
                    claimLimitType: claimLimitType,
                    couponCode: couponCode,
                    imageUrl: uploadedImageUrl,
                    videoUrl: uploadedVideoUrl,
                    mediaType: finalMediaType,
                    scheduleType: scheduleType,
                    daysOfWeek: Array(selectedDays),
                    startTime: startTime,
                    endTime: endTime,
                    validUntil: isoDate
                )
            }
            onCreated()
            dismiss()
        } catch {
            errorMsg = error.localizedDescription
        }
        isSaving = false
    }
}
