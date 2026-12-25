import SwiftUI
import MapKit
import UIKit

struct ClinicMapView: View {
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appReduceMotion) private var reduceMotion
    @Environment(TabBarCollapseController.self) private var tabBarController: TabBarCollapseController?
    @State private var viewModel = MapViewModel()
    @State private var locationService = LocationService()
    @State private var clinicForDetail: VetClinic?
    @State private var shouldFocusOnUserLocation = false
    @State private var isShowingLocationSettingsAlert = false
    @State private var showEmergencyContacts = false

    var body: some View {
        ZStack {
            Map(position: $viewModel.cameraPosition, selection: $viewModel.selectedClinicID) {
                UserAnnotation()

                ForEach(viewModel.mappableClinics) { clinic in
                    if let coordinate = clinic.mapCoordinate {
                        let isSelected = viewModel.selectedClinicID == clinic.id
                        let isOpen = clinic.isOpen(at: viewModel.availabilityNow)
                        Annotation(coordinate: coordinate) {
                            ClinicMapPinView(isSelected: isSelected, isOpen: isOpen)
                        } label: {
                            Text(
                                [clinic.name, clinic.availabilityLabel(at: viewModel.availabilityNow)]
                                    .compactMap { $0 }
                                    .joined(separator: "・")
                            )
                        }
                        .tint(AppTheme.primary)
                        .tag(clinic.id)
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            .mapControls {
                MapCompass()
                MapScaleView()
            }
            .ignoresSafeArea()
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            topOverlay
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 10)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            clinicCarousel
                .appFluidMotion(value: viewModel.isLoading)
                .appFluidMotion(value: viewModel.filteredClinics.isEmpty)
                .appFluidMotion(value: viewModel.isUrgentMode)
                .padding(.bottom, tabBarController != nil ? 78 : 12)
        }
        .onAppear {
            viewModel.loadClinics()
            // Reading the current status does not show a system prompt.
            locationService.refreshAuthorizationStatus()
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            locationService.refreshAuthorizationStatus()
        }
        .onChange(of: locationService.currentLocation) { _, location in
            viewModel.updateContextualLocation(location)
            guard shouldFocusOnUserLocation, let location else { return }
            shouldFocusOnUserLocation = false
            viewModel.focusOnUserLocation(location)
        }
        .onChange(of: locationService.locationRequestFailed) { _, failed in
            if failed {
                shouldFocusOnUserLocation = false
            }
        }
        .onChange(of: locationService.authorizationStatus) { _, _ in
            if locationService.requiresSettingsRecovery {
                shouldFocusOnUserLocation = false
            }
        }
        .sheet(item: $clinicForDetail) { clinic in
            ClinicDetailView(clinic: clinic)
        }
        .sheet(isPresented: $showEmergencyContacts) { EmergencyContactsView() }
        .alert("需要定位權限", isPresented: $isShowingLocationSettingsAlert) {
            Button("取消", role: .cancel) {}
            Button("開啟設定") {
                openLocationSettings()
            }
        } message: {
            Text(locationSettingsRecoveryMessage)
        }
    }

    private var topOverlay: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("附近獸醫")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)

                    Text(resultCountText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .appSnappyMotion(value: viewModel.filteredClinics.count)
                        .appSnappyMotion(value: viewModel.isUrgentMode)
                }

                Spacer()

                Button {
                    Haptics.light()
                    focusOnUserLocation()
                } label: {
                    Image(systemName: "location.fill")
                        .font(.headline)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                .tint(AppTheme.primary)
                .accessibilityLabel("定位到目前位置")
                .accessibilityHint(locationButtonAccessibilityHint)
            }

            if locationService.requiresSettingsRecovery {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Label(locationSettingsRecoveryMessage, systemImage: "location.slash.fill")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Spacer(minLength: 4)

                    Button("開啟設定") {
                        openLocationSettings()
                    }
                    .font(.caption.weight(.semibold))
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.roundedRectangle(radius: AppTheme.compactRadius))
                    .tint(AppTheme.primary)
                    .accessibilityHint("前往系統設定更改 VetMap 定位權限")
                }
                .appBanner()
            } else if locationService.locationRequestFailed {
                Label("暫時無法取得位置，請稍後再試", systemImage: "location.slash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .appBanner()
            }

            if let pendingLocationMessage {
                Label(pendingLocationMessage, systemImage: "mappin.slash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(pendingLocationMessage)
                    .appBanner()
            }

            ClinicSearchField(text: $viewModel.filter.query, placeholder: "搜尋診所、地址、服務")
            urgentCareControl
            if viewModel.isUrgentMode {
                VStack(alignment: .leading, spacing: 8) {
                    ClinicUrgentContext(
                        selectedClinic: viewModel.filteredClinics.first { $0.id == viewModel.selectedClinicID },
                        date: viewModel.availabilityNow
                    )
                    Button {
                        Haptics.light()
                        showEmergencyContacts = true
                    } label: {
                        Label("離線聯絡卡", systemImage: "phone.badge.waveform")
                    }
                    .font(.caption.weight(.medium))
                    .buttonStyle(.bordered)
                }
                .appBanner()
            } else {
                ClinicFilterControls(filter: $viewModel.filter)
                    .appReveal()
            }
        }
        .padding(12)
        .liquidGlass(cornerRadius: AppTheme.cardRadius)
        .appFluidMotion(value: locationService.requiresSettingsRecovery)
        .appFluidMotion(value: locationService.locationRequestFailed)
        .appFluidMotion(value: pendingLocationMessage)
        .appFluidMotion(value: viewModel.isUrgentMode)
    }

    private var resultCountText: String {
        if viewModel.isUrgentMode {
            return "急需模式：現正營業 \(viewModel.filteredClinics.count) / \(viewModel.directoryClinics.count) 間・地圖 \(viewModel.mappableClinics.count) 個標記"
        }

        if viewModel.filter.isActive {
            return "目錄 \(viewModel.filteredClinics.count) / \(viewModel.directoryClinics.count) 間・地圖 \(viewModel.mappableClinics.count) 個標記"
        }

        return "目錄 \(viewModel.directoryClinics.count) 間・地圖 \(viewModel.mappableClinics.count) 個標記"
    }

    private var pendingLocationMessage: String? {
        let count = viewModel.pendingLocationCount
        guard count > 0 else { return nil }
        return "\(count) 間診所位置待確認，仍可在下方目錄查看詳情"
    }

    private var urgentCareControl: some View {
        let isDark = colorScheme == .dark
        let urgentIdleFill = isDark
            ? Color(red: 0.27, green: 0.16, blue: 0.06).opacity(0.95)
            : Color(red: 0.99, green: 0.93, blue: 0.85).opacity(0.96)
        let urgentIdleText = isDark ? AppTheme.primaryDarkText : AppTheme.primary
        let urgentStroke = viewModel.isUrgentMode
            ? Color.white.opacity(0.22)
            : urgentIdleText.opacity(isDark ? 0.46 : 0.36)
        let urgentShadow = viewModel.isUrgentMode
            ? AppTheme.warning.opacity(isDark ? 0.36 : 0.28)
            : Color.black.opacity(isDark ? 0.20 : 0.05)

        return Button {
            let wasUrgent = viewModel.isUrgentMode
            if wasUrgent {
                Haptics.light()
            } else {
                Haptics.medium()
            }
            viewModel.toggleUrgentMode()
            if !wasUrgent {
                focusOnUserLocation()
            }
        } label: {
            Label(
                viewModel.isUrgentMode ? "結束急需模式" : "急需睇獸醫",
                systemImage: viewModel.isUrgentMode ? "xmark.circle.fill" : "cross.case.fill"
            )
            .contentTransition(.symbolEffect(.replace))
            .font(.subheadline.weight(.bold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(viewModel.isUrgentMode ? Color.white : urgentIdleText)
            .background(
                viewModel.isUrgentMode ? AppTheme.warning : urgentIdleFill,
                in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous)
                    .stroke(urgentStroke, lineWidth: 1)
            )
            .shadow(color: urgentShadow, radius: 8, y: 3)
        }
        .buttonStyle(.appCard)
        .accessibilityLabel(viewModel.isUrgentMode ? "急需模式已啟用，按兩下結束" : "急需睇獸醫")
        .accessibilityValue(viewModel.isUrgentMode ? "已啟用" : "未啟用")
        .accessibilityHint(viewModel.isUrgentMode ? "結束急需模式並回復一般診所目錄" : "只顯示有現行官方營業資料並確認此刻營業中的診所")
        .accessibilityAddTraits(viewModel.isUrgentMode ? .isSelected : [])
        .appSnappyMotion(value: viewModel.isUrgentMode)
    }

    @ViewBuilder
    private var clinicCarousel: some View {
        if viewModel.isLoading && viewModel.clinics.isEmpty {
            ShimmerRow()
                .padding(.horizontal, 16)
                .frame(height: 132)
                .accessibilityLabel("正在載入診所資料")
                .appBottomDock()
        } else if viewModel.filteredClinics.isEmpty {
            mapEmptyState
                .padding(.horizontal, 16)
                .frame(height: 132)
                .appBottomDock()
        } else {
            GeometryReader { proxy in
                let cardWidth = min(max(proxy.size.width - 40, 280), 360)
                let carouselInset = max((proxy.size.width - cardWidth) / 2, 16)

                ScrollViewReader { scrollProxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 10) {
                            ForEach(viewModel.filteredClinics) { clinic in
                                ClinicRowView(
                                    clinic: clinic,
                                    currentLocation: locationService.currentLocation,
                                    availabilityDate: viewModel.availabilityNow,
                                    isSelected: viewModel.selectedClinicID == clinic.id,
                                    isUrgentMode: viewModel.isUrgentMode,
                                    onCall: {
                                        call(clinic)
                                    },
                                    onNavigate: {
                                        navigate(to: clinic)
                                    },
                                    onOpenDetails: {
                                        clinicForDetail = clinic
                                    }
                                )
                                .frame(width: cardWidth)
                                .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                    content
                                        .scaleEffect(phase.isIdentity || reduceMotion ? 1 : 0.965)
                                        .opacity(phase.isIdentity || reduceMotion ? 1 : 0.88)
                                }
                                .id(clinic.id)
                                .onTapGesture {
                                    focusOnClinic(clinic)
                                }
                                .accessibilityAddTraits(.isButton)
                                .accessibilityAction {
                                    focusOnClinic(clinic)
                                }
                            }
                        }
                        .padding(.horizontal, carouselInset)
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.viewAligned)
                    .onAppear {
                        scrollToSelectedClinic(
                            viewModel.selectedClinicID,
                            using: scrollProxy
                        )
                    }
                    .onChange(of: viewModel.selectedClinicID) { _, clinicID in
                        scrollToSelectedClinic(clinicID, using: scrollProxy)
                    }
                }
            }
            .frame(height: viewModel.isUrgentMode ? 228 : 192)
            .appBottomDock()
        }
    }

    private func scrollToSelectedClinic(
        _ clinicID: String?,
        using proxy: ScrollViewProxy
    ) {
        guard
            let clinicID,
            viewModel.filteredClinics.contains(where: { $0.id == clinicID })
        else {
            return
        }

        withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
            proxy.scrollTo(clinicID, anchor: .center)
        }
    }

    private func focusOnClinic(_ clinic: VetClinic) {
        if viewModel.selectedClinicID != clinic.id {
            Haptics.selection()
        }
        withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
            viewModel.focus(on: clinic)
        }
    }

    private var mapEmptyState: some View {
        let isDark = colorScheme == .dark
        let accentTint = isDark ? AppTheme.primaryDarkText : AppTheme.primary

        return HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .font(.headline)
                .foregroundStyle(accentTint)
                .frame(width: 44, height: 44)
                .background(AppTheme.primary.opacity(isDark ? 0.24 : 0.12), in: RoundedRectangle(cornerRadius: AppTheme.cardRadius, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Group {
                    if viewModel.networkError != nil {
                        Text("無法載入診所資料")
                    } else if viewModel.clinics.isEmpty {
                        Text("暫未有已審核診所")
                    } else if viewModel.isUrgentMode {
                        Text("暫未找到營業中診所")
                    } else {
                        Text("沒有符合條件")
                    }
                }
                .font(.subheadline.weight(.semibold))

                Group {
                    if viewModel.networkError != nil {
                        Text("請檢查網絡連線後重試")
                    } else if viewModel.clinics.isEmpty {
                        Text("請到「診所」分頁提交資料")
                    } else if viewModel.isUrgentMode {
                        Text("只顯示有現行官方營業資料並確認此刻營業中；出發前請先致電")
                    } else {
                        Text(viewModel.filter.activeDescription)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            }

            Spacer()

            if viewModel.networkError != nil {
                Button {
                    Haptics.light()
                    viewModel.retryLoad()
                } label: {
                    Text("重試")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                .tint(accentTint)
            } else if viewModel.isUrgentMode {
                Button {
                    Haptics.light()
                    viewModel.deactivateUrgentMode()
                } label: {
                    Text("顯示全部")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                .tint(accentTint)
            } else if viewModel.filter.isActive {
                Button {
                    Haptics.light()
                    viewModel.clearFilters()
                } label: {
                    Text("清除")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.cardRadius))
                .tint(accentTint)
            }
        }
        .padding(14)
        .liquidGlass(cornerRadius: AppTheme.cardRadius)
    }

    private func focusOnUserLocation() {
        shouldFocusOnUserLocation = true

        switch locationService.requestLocationFromButton() {
        case .requestedPermission:
            break
        case .requestedLocation:
            // Recenter immediately when a cached fix exists, then apply the
            // fresh one-shot result when CLLocationManager returns it.
            if let location = locationService.currentLocation {
                viewModel.updateContextualLocation(location)
                viewModel.focusOnUserLocation(location)
            }
        case .requiresSettings:
            shouldFocusOnUserLocation = false
            isShowingLocationSettingsAlert = true
        }
    }

    private var locationSettingsRecoveryMessage: String {
        if locationService.authorizationStatus == .restricted {
            return "此裝置限制了定位服務，請在「設定」檢查定位服務或裝置限制。"
        }

        return "定位權限已關閉，請在「設定」允許 VetMap 於使用 App 期間取用位置。"
    }

    private var locationButtonAccessibilityHint: String {
        if locationService.requiresSettingsRecovery {
            return "顯示前往系統設定的選項"
        }

        if locationService.canUseLocation {
            return "取得最新位置並將地圖移到附近"
        }

        return "請求使用位置，以顯示附近診所"
    }

    private func openLocationSettings() {
        guard let url = URL(string: UIApplication.openSettingsURLString) else {
            return
        }

        openURL(url)
    }

    private func call(_ clinic: VetClinic) {
        guard let phone = callablePhone(for: clinic), let url = URL(string: "tel:\(phone)") else {
            return
        }
        openURL(url)
    }

    private func navigate(to clinic: VetClinic) {
        guard let coordinate = clinic.mapCoordinate else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: coordinate))
        item.name = clinic.name
        item.openInMaps(launchOptions: [
            MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDriving
        ])
    }

    private func callablePhone(for clinic: VetClinic) -> String? {
        guard let firstNumber = clinic.phone
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { "/,;|".contains($0) })
            .first
        else {
            return nil
        }

        let normalized = firstNumber.filter { $0.isNumber || $0 == "+" }
        return normalized.isEmpty ? nil : normalized
    }
}

private struct ClinicMapPinView: View {
    let isSelected: Bool
    let isOpen: Bool
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var isPulsing = false

    private var pinColor: Color {
        isOpen ? Color.green : AppTheme.primary
    }

    var body: some View {
        ZStack {
            if isSelected && !reduceMotion {
                Circle()
                    .stroke(pinColor.opacity(isPulsing ? 0 : 0.45), lineWidth: 2)
                    .frame(width: 34, height: 34)
                    .scaleEffect(isPulsing ? 1.85 : 1.0)
            }

            Image(systemName: "cross.case.fill")
                .font(.system(size: isSelected ? 16 : 13, weight: .bold))
                .foregroundStyle(.white)
                .padding(isSelected ? 8 : 6)
                .background(
                    LinearGradient(
                        colors: [pinColor, pinColor.opacity(0.85)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    in: Circle()
                )
                .overlay(
                    Circle()
                        .stroke(.white, lineWidth: isSelected ? 2.5 : 1.5)
                )
                .shadow(
                    color: .black.opacity(isSelected ? 0.28 : 0.14),
                    radius: isSelected ? 6 : 3,
                    y: 2
                )
                .scaleEffect(isSelected && !reduceMotion ? 1.15 : 1.0)
        }
        .appSnappyMotion(value: isSelected)
        .onAppear {
            updatePulse()
        }
        .onChange(of: isSelected) { _, _ in
            updatePulse()
        }
        .onChange(of: reduceMotion) { _, _ in
            updatePulse()
        }
    }

    private func updatePulse() {
        guard isSelected, !reduceMotion else {
            isPulsing = false
            return
        }
        isPulsing = false
        withAnimation(AppMotion.pulse(reduceMotion: reduceMotion)) {
            isPulsing = true
        }
    }
}

#Preview {
    ClinicMapView()
}
