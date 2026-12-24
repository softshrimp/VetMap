import SwiftUI
import MapKit
import UIKit

struct ClinicMapView: View {
    @Binding var urgentRequested: Bool
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.appReduceMotion) private var reduceMotion
    @State private var viewModel = MapViewModel()
    @State private var locationService = LocationService()
    @State private var clinicForDetail: VetClinic?
    @State private var shouldFocusOnUserLocation = false
    @State private var isShowingLocationSettingsAlert = false
    @State private var urgentPulseDrawn = false
    /// 跟卡片實際高度走，字級放大時都唔會被裁。
    @State private var carouselHeight: CGFloat = 208
    @State private var showsCompactPins = false

    var body: some View {
        ZStack {
            Map(position: $viewModel.cameraPosition, selection: $viewModel.selectedClinicID) {
                UserAnnotation()

                ForEach(viewModel.mappableClinics) { clinic in
                    if let coordinate = clinic.mapCoordinate {
                        Annotation(coordinate: coordinate, anchor: .bottom) {
                            ClinicPin(
                                isOpen: clinic.isOpen(at: viewModel.availabilityNow),
                                isSelected: viewModel.selectedClinicID == clinic.id,
                                isCompact: showsCompactPins
                            )
                            .accessibilityLabel(
                                [clinic.name, clinic.availabilityLabel(at: viewModel.availabilityNow)]
                                    .compactMap { $0 }
                                    .joined(separator: "・")
                            )
                        } label: {
                            Text(clinic.name)
                        }
                        .annotationTitles(showsCompactPins ? .hidden : .automatic)
                        .tint(AppTheme.primary)
                        .tag(clinic.id)
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic))
            // 系統定位點跟地圖主色；藍色係「你喺度」，唔會同啡色診所針撈亂。
            .tint(.blue)
            .onMapCameraChange(frequency: .onEnd) { context in
                showsCompactPins = context.region.span.latitudeDelta > MapViewModel.compactPinSpan
            }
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
                .appMotion(value: viewModel.isFirstLoad)
                .appMotion(value: viewModel.filteredClinics.isEmpty)
                .appMotion(value: viewModel.isUrgentMode)
                .padding(.bottom, 10)
        }
        // 地圖文字唔會同狀態列嘅時間疊埋。
        .overlay(alignment: .top) {
            Color.clear
                .frame(height: 0)
                .background(.ultraThinMaterial, ignoresSafeAreaEdges: .top)
                .allowsHitTesting(false)
        }
        // 浮層再大就會遮晒個地圖；「診所」分頁提供同一份名單嘅完整字級。
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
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
        .onChange(of: urgentRequested, initial: true) { _, requested in
            guard requested else { return }
            urgentRequested = false
            guard !viewModel.isUrgentMode else { return }
            viewModel.activateUrgentMode()
            focusOnUserLocation()
        }
        .onChange(of: locationService.failedRequestCount) { _, _ in
            shouldFocusOnUserLocation = false
        }
        .onChange(of: locationService.authorizationStatus) { _, _ in
            if locationService.requiresSettingsRecovery {
                shouldFocusOnUserLocation = false
            }
        }
        .sheet(item: $clinicForDetail) { clinic in
            ClinicDetailView(clinic: clinic)
        }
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
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("附近獸醫")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)

                    Text(resultCountText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        // 成句換字唔做逐字動畫，中途先唔會變成亂碼。
                        .contentTransition(.identity)
                }

                Spacer()

                Button {
                    focusOnUserLocation()
                } label: {
                    // 搵緊位置時箭嘴逐層亮起，定位完成即停。
                    Image(systemName: "location.fill")
                        .font(.headline)
                        .symbolEffect(
                            .pulse,
                            isActive: shouldFocusOnUserLocation && !reduceMotion
                        )
                        .foregroundStyle(AppTheme.primaryInk)
                        .frame(width: 44, height: 44)
                        .background(
                            AppTheme.primaryInk.opacity(0.12),
                            in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
                        )
                }
                .buttonStyle(PressableCardStyle())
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
                    .tint(AppTheme.primaryInk)
                    .accessibilityHint("前往系統設定更改 VetMap 定位權限")
                }
                .appReveal()
            } else if locationService.locationRequestFailed {
                Label(
                    locationService.currentLocation == nil
                        ? "暫時無法取得位置，請稍後再試"
                        : "未能更新位置，距離按上次位置計算",
                    systemImage: "location.slash"
                )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .appReveal()
            }

            if let pendingLocationMessage {
                Label(pendingLocationMessage, systemImage: "mappin.slash")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel(pendingLocationMessage)
                    .appReveal()
            }

            ClinicSearchField(text: $viewModel.filter.query, placeholder: "搜尋診所、地址、服務")
            urgentCareControl
            ClinicFilterControls(filter: $viewModel.filter)
        }
        .padding(12)
        .liquidGlass(cornerRadius: AppTheme.cardRadius)
        .appMotion(value: locationService.requiresSettingsRecovery)
        .appMotion(value: locationService.locationRequestFailed)
        .appMotion(value: pendingLocationMessage)
    }

    private var resultCountText: String {
        if viewModel.isUrgentMode {
            return String(localized: "急需模式：現正營業 \(viewModel.filteredClinics.count) / \(viewModel.directoryClinics.count) 間・地圖 \(viewModel.mappableClinics.count) 個標記")
        }

        if viewModel.filter.isActive {
            return String(localized: "目錄 \(viewModel.filteredClinics.count) / \(viewModel.directoryClinics.count) 間・地圖 \(viewModel.mappableClinics.count) 個標記")
        }

        return String(localized: "目錄 \(viewModel.directoryClinics.count) 間・地圖 \(viewModel.mappableClinics.count) 個標記")
    }

    private var pendingLocationMessage: String? {
        let count = viewModel.pendingLocationCount
        guard count > 0 else { return nil }
        return String(localized: "\(count) 間診所位置待確認，仍可在下方目錄查看詳情")
    }

    private var urgentCareControl: some View {
        Button {
            let wasUrgent = viewModel.isUrgentMode
            viewModel.toggleUrgentMode()
            if !wasUrgent {
                focusOnUserLocation()
            }
        } label: {
            HStack(spacing: 10) {
                if viewModel.isUrgentMode {
                    UrgentPulse(isActive: urgentPulseDrawn)
                        .onAppear { urgentPulseDrawn = true }
                        .onDisappear { urgentPulseDrawn = false }
                } else {
                    Image(systemName: "cross.case.fill")
                }
                // 急需嗰下要即刻睇得明，字直接換，只有底色過渡。
                Text(viewModel.isUrgentMode ? "結束急需模式" : "急需睇獸醫")
                    .contentTransition(.identity)
            }
            .font(.subheadline.weight(.bold))
            .frame(maxWidth: .infinity, minHeight: 46)
            .foregroundStyle(viewModel.isUrgentMode ? Color.white : AppTheme.primaryInk)
            .background(
                viewModel.isUrgentMode ? AppTheme.warning : AppTheme.primaryInk.opacity(0.12),
                in: RoundedRectangle(cornerRadius: AppTheme.controlRadius, style: .continuous)
            )
        }
        .buttonStyle(PressableCardStyle())
        .sensoryFeedback(.impact, trigger: viewModel.isUrgentMode)
        .accessibilityLabel(viewModel.isUrgentMode ? "急需模式已啟用，按兩下結束" : "急需睇獸醫")
        .accessibilityValue(viewModel.isUrgentMode ? "已啟用" : "未啟用")
        .accessibilityHint(viewModel.isUrgentMode ? "結束急需模式並回復一般診所目錄" : "只顯示有現行官方營業資料並確認此刻營業中的診所")
        .accessibilityAddTraits(viewModel.isUrgentMode ? .isSelected : [])
        .appMotion(value: viewModel.isUrgentMode)
    }

    @ViewBuilder
    private var clinicCarousel: some View {
        if viewModel.isFirstLoad {
            PawTrailLoader("正在載入診所資料")
                .frame(maxWidth: .infinity)
                .padding(20)
                .liquidGlass(cornerRadius: AppTheme.cardRadius)
                .padding(.horizontal, 16)
                .frame(minHeight: 132)
                .appReveal()
        } else if viewModel.filteredClinics.isEmpty {
            mapEmptyState
                .padding(.horizontal, 16)
                .frame(minHeight: 132)
                .appReveal()
        } else {
            GeometryReader { proxy in
                let cardWidth = min(max(proxy.size.width - 40, 280), 360)
                let carouselInset = max((proxy.size.width - cardWidth) / 2, 16)

                ScrollViewReader { scrollProxy in
                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(alignment: .top, spacing: 10) {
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
                                .fixedSize(horizontal: false, vertical: true)
                                // Lazy 橫列只會回報外框高度，所以直接量揀中嗰張卡。
                                .onGeometryChange(for: CGFloat.self) { [isSelected = viewModel.selectedClinicID == clinic.id] geometry in
                                    isSelected ? geometry.size.height : 0
                                } action: { height in
                                    if height > 0 { carouselHeight = height + 4 }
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
                        .padding(.vertical, 2)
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
            .frame(height: carouselHeight)
            .appMotion(value: carouselHeight)
            .appReveal()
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
        withAnimation(AppMotion.animation(reduceMotion: reduceMotion)) {
            viewModel.focus(on: clinic)
        }
    }

    private var mapEmptyState: some View {
        HStack(spacing: 12) {
            PetFace(
                mood: viewModel.networkError != nil
                    ? .alert
                    : viewModel.clinics.isEmpty ? .sleeping : .searching,
                size: 48
            )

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
                    viewModel.retryLoad()
                } label: {
                    Text("重試")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.controlRadius))
                .tint(AppTheme.primaryInk)
            } else if viewModel.isUrgentMode {
                Button {
                    viewModel.deactivateUrgentMode()
                } label: {
                    Text("顯示全部")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.controlRadius))
                .tint(AppTheme.primaryInk)
            } else if viewModel.filter.isActive {
                Button {
                    viewModel.clearFilters()
                } label: {
                    Text("清除")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: AppTheme.controlRadius))
                .tint(AppTheme.primaryInk)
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
            return String(localized: "此裝置限制了定位服務，請在「設定」檢查定位服務或裝置限制。")
        }

        return String(localized: "定位權限已關閉，請在「設定」允許 VetMap 於使用 App 期間取用位置。")
    }

    private var locationButtonAccessibilityHint: String {
        if locationService.requiresSettingsRecovery {
            return String(localized: "顯示前往系統設定的選項")
        }

        if locationService.canUseLocation {
            return String(localized: "取得最新位置並將地圖移到附近")
        }

        return String(localized: "請求使用位置，以顯示附近診所")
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

#Preview {
    ClinicMapView(urgentRequested: .constant(false))
}
