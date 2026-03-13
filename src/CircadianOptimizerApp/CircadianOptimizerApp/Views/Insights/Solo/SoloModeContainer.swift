import SwiftUI

// MARK: - Solo View Type
enum SoloViewType: Hashable {
    case weekly
    case monthly
}

// MARK: - Solo Mode Container
/// Container view that allows toggling between weekly and monthly views
struct SoloModeContainer: View {
    @StateObject private var viewModel = SoloModeViewModel()
    @State private var selectedView: SoloViewType = .weekly
    
    var body: some View {
        VStack(spacing: 0) {
            // Title and subtitle (consistent with other tabs)
            headerSection
            
            // View type selector (using Schedule-style segmented picker)
            viewTypeSelector
            
            // Content
            Group {
                if selectedView == .weekly {
                    SoloWeeklyView(viewModel: viewModel)
                } else {
                    SoloMonthlyView(viewModel: viewModel)
                }
            }
            .transition(.asymmetric(
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
        }
    }
    
    // MARK: - View Type Selector (Schedule-style)
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text("Logbook")
                .font(.h1)

            Text("Track your progress and growth")
                .font(.bodySecondary)
                .foregroundColor(.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 24)
        .padding(.top, 20)
        .padding(.bottom, 4)
        .background(.ultraThinMaterial.opacity(0.3))
    }
    
    private var viewTypeSelector: some View {
        Picker("View Type", selection: $selectedView) {
            Text("Week").tag(SoloViewType.weekly)
            Text("Month").tag(SoloViewType.monthly)
        }
        .pickerStyle(SegmentedPickerStyle())
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .onChange(of: selectedView) { _, newValue in
            withAnimation(.spring(response: 0.3)) {
                if newValue == .weekly {
                    if viewModel.weekData == nil {
                        viewModel.loadCurrentWeekData()
                    }
                } else {
                    if viewModel.monthlyData == nil {
                        viewModel.loadCurrentMonthData()
                    }
                }
            }
        }
    }
}


// MARK: - Preview
struct SoloModeContainer_Previews: PreviewProvider {
    static var previews: some View {
        SoloModeContainer()
    }
}

