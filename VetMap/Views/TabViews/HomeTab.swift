import SwiftUI

struct HomeTab: View {
    @Binding var urgentRequested: Bool

    var body: some View {
        ClinicMapView(urgentRequested: $urgentRequested)
    }
}

#Preview {
    HomeTab(urgentRequested: .constant(false))
}
