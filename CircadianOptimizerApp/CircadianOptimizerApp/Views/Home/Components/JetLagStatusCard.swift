import SwiftUI

// MARK: - Jet Lag Status Card
/// Displays jet lag adjustment progress and provides recommendations for travelers
struct JetLagStatusCard: View {
    @ObservedObject private var timezoneManager = TimezoneManager.shared
    @State private var showRecommendations = false
    
    var body: some View {
        Group {
            switch timezoneManager.travelState {
            case .traveling(let days, let hoursOffset):
                travelingCard(days: days, hoursOffset: hoursOffset)
            case .adapted:
                adaptedCard()
            case .home:
                EmptyView()
            }
        }
    }
    
    // MARK: - Traveling Card
    private func travelingCard(days: Int, hoursOffset: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: "airplane.circle.fill")
                    .font(.title2)
                    .foregroundColor(.blue)
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Jet Lag Adjustment")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Day \(days + 1) • \(abs(hoursOffset))h timezone change")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                Button(action: {
                    showRecommendations.toggle()
                }) {
                    Image(systemName: showRecommendations ? "chevron.up.circle.fill" : "info.circle.fill")
                        .font(.title3)
                        .foregroundColor(.blue)
                }
            }
            
            // Progress bar
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Circadian Shift Progress")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    Text("\(Int(timezoneManager.jetLagAdjustmentFactor * 100))%")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(progressColor)
                }
                
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        // Background
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.gray.opacity(0.2))
                            .frame(height: 8)
                        
                        // Progress
                        RoundedRectangle(cornerRadius: 4)
                            .fill(
                                LinearGradient(
                                    colors: [progressColor.opacity(0.7), progressColor],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geometry.size.width * timezoneManager.jetLagAdjustmentFactor, height: 8)
                            .animation(.easeInOut(duration: 0.5), value: timezoneManager.jetLagAdjustmentFactor)
                    }
                }
                .frame(height: 8)
            }
            
            // Circadian rhythm explanation
            HStack(spacing: 8) {
                Image(systemName: bodyClockIcon(progress: timezoneManager.jetLagAdjustmentFactor))
                    .font(.caption)
                    .foregroundColor(.blue)
                
                Text(bodyClockDescription(
                    progress: timezoneManager.jetLagAdjustmentFactor,
                    hoursOffset: hoursOffset
                ))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            // Recommendations (expandable)
            if showRecommendations {
                recommendationsSection
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(uiColor: .systemBackground))
                .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
        .padding(.horizontal, 16)
        .animation(.easeInOut(duration: 0.3), value: showRecommendations)
    }
    
    // MARK: - Adapted Card
    private func adaptedCard() -> some View {
        HStack(spacing: 12) {
            Image(systemName: "checkmark.circle.fill")
                .font(.title2)
                .foregroundColor(.green)
            
            VStack(alignment: .leading, spacing: 2) {
                Text("Fully Adapted")
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text("Your circadian rhythm has adjusted to the new timezone")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button(action: {
                // Dismiss the adapted notification
                TimezoneManager.shared.travelState = .home
            }) {
                Image(systemName: "xmark.circle.fill")
                    .font(.title3)
                    .foregroundColor(.gray)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.green.opacity(0.1))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.green.opacity(0.3), lineWidth: 1)
                )
        )
        .padding(.horizontal, 16)
    }
    
    // MARK: - Recommendations Section
    private var recommendationsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Divider()
            
            Text("Recovery Tips")
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
            
            ForEach(Array(timezoneManager.getJetLagRecommendations().prefix(5).enumerated()), id: \.offset) { index, recommendation in
                HStack(alignment: .top, spacing: 8) {
                    // Icon based on recommendation type
                    Image(systemName: iconForRecommendation(recommendation))
                        .font(.caption)
                        .foregroundColor(.blue)
                        .frame(width: 20)
                    
                    Text(recommendation)
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
    
    // MARK: - Helpers
    private var progressColor: Color {
        let progress = timezoneManager.jetLagAdjustmentFactor
        if progress < 0.3 {
            return .red
        } else if progress < 0.7 {
            return .orange
        } else {
            return .green
        }
    }
    
    private func bodyClockIcon(progress: Double) -> String {
        if progress < 0.3 {
            return "clock.arrow.2.circlepath" // Shifting
        } else if progress < 0.7 {
            return "arrow.triangle.2.circlepath" // Transitioning
        } else {
            return "checkmark.circle" // Nearly aligned
        }
    }
    
    private func bodyClockDescription(progress: Double, hoursOffset: Int) -> String {
        let bodyWeight = Int((1.0 - progress) * 100)
        let localWeight = Int(progress * 100)
        
        if progress < 0.3 {
            return "Your body clock is \(bodyWeight)% on home time, \(localWeight)% on local time"
        } else if progress < 0.7 {
            return "Shifting: \(bodyWeight)% home time → \(localWeight)% local time"
        } else {
            return "Nearly aligned with local timezone (\(localWeight)% adapted)"
        }
    }
    
    private func iconForRecommendation(_ text: String) -> String {
        if text.contains("💡") {
            return "sun.max.fill"
        } else if text.contains("🌙") {
            return "moon.fill"
        } else if text.contains("🏃") {
            return "figure.run"
        } else if text.contains("🍽️") {
            return "fork.knife"
        } else if text.contains("😴") {
            return "bed.double.fill"
        } else {
            return "info.circle.fill"
        }
    }
}

// MARK: - Preview
struct JetLagStatusCard_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: 20) {
            // Traveling state
            JetLagStatusCard()
            
            // Adapted state
            JetLagStatusCard()
        }
        .padding()
        .background(Color(uiColor: .systemGroupedBackground))
        .previewLayout(.sizeThatFits)
        .onAppear {
            // Simulate traveling state for preview
            TimezoneManager.shared.travelState = .traveling(daysInNewTimezone: 2, hoursOffset: 8)
        }
    }
}
