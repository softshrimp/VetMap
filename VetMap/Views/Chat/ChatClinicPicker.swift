import SwiftUI

struct ChatClinicPicker: View {
    let onSelect: (VetClinic) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = ClinicsViewModel()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("名片會加入草稿，確認內容後才傳送。營業狀態不會隨名片更新。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                if viewModel.isLoading && viewModel.clinics.isEmpty {
                    ForEach(0..<3, id: \.self) { _ in
                        ShimmerRow()
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    .appReveal()
                } else if let error = viewModel.networkError {
                    Text(error).foregroundStyle(AppTheme.warning)
                        .appReveal()
                    Button("重新載入") {
                        Haptics.light()
                        Task { await viewModel.loadClinics() }
                    }
                } else if viewModel.filteredClinics.isEmpty {
                    EmptyStateView.noResults
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .appReveal()
                } else {
                    ForEach(viewModel.filteredClinics) { clinic in
                        Button {
                            Haptics.light()
                            onSelect(clinic)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                ClinicAvatar(name: clinic.name, size: 38, font: .subheadline)
                                    .accessibilityHidden(true)

                                VStack(alignment: .leading, spacing: 3) {
                                    Text(clinic.name)
                                        .font(.subheadline.weight(.semibold))
                                    Text(clinic.address)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(2)
                                }

                                Spacer(minLength: 6)

                                Image(systemName: "plus.circle.fill")
                                    .font(.title3)
                                    .foregroundStyle(AppTheme.primary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.vertical, 2)
                        }
                        .tint(.primary)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .organicBackground()
            .appMotion(value: viewModel.isLoading)
            .appMotion(value: viewModel.filteredClinics.map(\.id))
            .navigationTitle("加入診所名片")
            .searchable(text: $viewModel.filter.query, prompt: "搜尋診所")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
            }
            .task { await viewModel.loadClinics() }
        }
    }
}
