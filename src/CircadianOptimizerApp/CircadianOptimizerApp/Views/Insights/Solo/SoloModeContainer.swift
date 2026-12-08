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
    
    /// New users see a calm placeholder for their first days instead of empty percentages.
    private var isLearningPeriod: Bool {
        guard CoachRedesignFlags.quietEnergyNumbers,
              let completed = UserPreferencesManager.shared.onboardingCompletionDate else {
            return false
        }
        let days = Calendar.current.dateComponents([.day], from: completed, to: Date()).day ?? 0
        return days < 3
    }

    var body: some View {
        VStack(spacing: 0) {
            // Title and subtitle (consistent with other tabs)
            headerSection

            if isLearningPeriod {
                learningPlaceholder
            } else {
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
    }

    private var learningPlaceholder: some View {
        VStack(spacing: 14) {
            Spacer(minLength: 40)
            Image(systemName: "leaf.circle")
                .font(.system(size: 48))
                .foregroundColor(.textSecondary)
            Text("Your patterns are taking shape")
                .font(.title3.weight(.semibold))
                .multilineTextAlignment(.center)
            Text("After a few days, you'll see how your sleep, daylight and small steps connect with how you feel. Nothing to do here yet.")
                .font(.subheadline)
                .foregroundColor(.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    // MARK: - View Type Selector (Schedule-style)
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Text(Tab.logbook.title)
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
                }
                // Monthly: let SoloMonthlyView.onAppear handle its own loading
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

