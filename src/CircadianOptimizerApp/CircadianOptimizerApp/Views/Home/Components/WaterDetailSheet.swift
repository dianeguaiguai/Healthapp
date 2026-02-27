import SwiftUI

// MARK: - Water Detail Sheet
/// Detailed view showing hydration progress, quick log buttons, and today's log
struct WaterDetailSheet: View {
    @ObservedObject private var hydrationManager = HydrationManager.shared
    @Environment(\.dismiss) private var dismiss
    
    // Auto-updates when hydrationManager.dailyTotal changes
    private var progress: Double {
        hydrationManager.getHydrationProgress()
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Large water bottle visualization
                    WaterBottleVisualization(
                        progress: progress,
                        total: hydrationManager.getDailyHydrationTotal(),
                        goal: hydrationManager.getHydrationGoal()
                    )
                    .frame(height: 200)
                    
                    // Progress text
                    VStack(spacing: 8) {
                        Text("\(hydrationManager.getDailyHydrationTotal())ml / \(hydrationManager.getHydrationGoal())ml")
                            .font(.title2)
                            .fontWeight(.bold)
                        
                        Text("\(Int(progress * 100))% of daily goal")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    // Quick log buttons (ONLY shown in detail sheet)
                    VStack(spacing: 16) {
                        Text("Quick Log")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        HStack(spacing: 16) {
                            QuickLogButton(
                                amount: 250,
                                icon: "drop.fill",
                                onTap: {
                                    hydrationManager.logHydration(amount: 250)
                                    HapticManager.shared.impact(style: .medium)
                                }
                            )
                            
                            QuickLogButton(
                                amount: 500,
                                icon: "drop.fill",
                                onTap: {
                                    hydrationManager.logHydration(amount: 500)
                                    HapticManager.shared.impact(style: .medium)
                                }
                            )
                        }
                    }
                    .padding()
                    .background(Color.blue.opacity(0.05))
                    .cornerRadius(16)
                    
                    // Today's hydration log entries
                    if !todayLogs.isEmpty {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Today's Log")
                                .font(.headline)
                                .foregroundColor(.primary)
                            
                            ForEach(todayLogs) { log in
                                HydrationLogRow(log: log)
                            }
                        }
                    }
                    
                    Spacer()
                }
                .padding()
            }
            .navigationTitle("Hydration")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
    
    private var todayLogs: [HydrationLog] {
        hydrationManager.getHydrationLogs(for: Date())
            .sorted { $0.timestamp > $1.timestamp }
    }
}

// MARK: - Supporting Views

struct QuickLogButton: View {
    let amount: Int
    let icon: String
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.title)
                Text("\(amount)ml")
                    .font(.caption)
                    .fontWeight(.semibold)
            }
            .foregroundColor(.blue)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(Color.blue.opacity(0.1))
            .cornerRadius(12)
        }
        .buttonStyle(.plain)
    }
}

struct WaterBottleVisualization: View {
    let progress: Double
    let total: Int
    let goal: Int
    
    var body: some View {
        ZStack(alignment: .bottom) {
            // Bottle outline (larger for detail view)
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color.blue, lineWidth: 4)
                .frame(width: 120, height: 180)
            
            // Water fill
            RoundedRectangle(cornerRadius: 12)
                .fill(waterFillColor)
                .frame(width: 112, height: max(8, 172 * min(progress, 1.0)))
                .padding(.bottom, 8)
            
            // Water drop icon
            Image(systemName: "drop.fill")
                .foregroundColor(.white)
                .font(.system(size: 40))
                .opacity(0.7)
        }
    }
    
    private var waterFillColor: Color {
        if progress < 0.5 {
            return Color.blue
        } else if progress < 1.0 {
            return Color.cyan
        } else {
            return Color.green
        }
    }
}

struct HydrationLogRow: View {
    let log: HydrationLog
    
    var body: some View {
        HStack {
            Image(systemName: "drop.fill")
                .foregroundColor(.blue)
            
            Text("\(log.amount)ml")
                .font(.subheadline)
                .fontWeight(.medium)
            
            Spacer()
            
            Text(log.timestamp, style: .time)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding()
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

// MARK: - Preview
#Preview {
    WaterDetailSheet()
}

