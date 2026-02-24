import SwiftUI

// MARK: - Water Bottle FAB
/// Floating action button showing water intake progress with visual fill
/// OPTIMIZED: Only updates when hydration actually changes, not every minute
struct WaterBottleFAB: View {
    // OPTIMIZED: Only observe dailyTotal changes, not the entire manager
    // This prevents updates when other manager properties change
    @ObservedObject private var hydrationManager = HydrationManager.shared
    let onTap: () -> Void
    
    // Cache values to prevent unnecessary recalculations
    // Updated only in onChange and onAppear, never during view rendering
    @State private var cachedProgress: Double = 0.0
    @State private var cachedDailyTotal: Int = 0
    @State private var cloudKitWater: Int = 0 // ✅ FIX: Cache CloudKit water amount
    
    // Computed property that only reads cached value (no state modification)
    private var progress: Double {
        cachedProgress
    }

    // ✅ FIX: Merge CloudKit + manager for total
    private var total: Int {
        let managerTotal = hydrationManager.dailyTotal
        return managerTotal + cloudKitWater
    }

    private var goal: Int {
        hydrationManager.getHydrationGoal()
    }
    
    @State private var isAutoLogged = false
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                ZStack {
                    // Background circle
                    Circle()
                        .fill(Color.cyan.opacity(0.15))
                        .frame(width: 32, height: 32)

                    // Circular progress ring
                    Circle()
                        .stroke(Color.cyan.opacity(0.2), lineWidth: 2.5)
                        .frame(width: 28, height: 28)
                    
                    Circle()
                        .trim(from: 0, to: min(progress, 1.0))
                        .stroke(waterFillColor, style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .frame(width: 28, height: 28)
                    
                    // Water drop icon overlay
                    Image(systemName: "drop.fill")
                        .foregroundColor(.white)
                        .font(.system(size: 12))
                        .opacity(0.8)
                    
                    // Auto-logged indicator badge
                    if isAutoLogged {
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                            .overlay(
                                Image(systemName: "sparkles")
                                    .font(.system(size: 5))
                                    .foregroundColor(.white)
                            )
                            .offset(x: 10, y: -10)
                    }
                }
                
                // Small label showing percentage
                Text("\(Int(progress * 100))%")
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .onAppear {
            // Initialize cache on appear
            loadCloudKitWater() // ✅ FIX: Load CloudKit data first
            updateProgressCache()
            checkAutoLoggedStatus()
        }
        // OPTIMIZED: Only update when dailyTotal actually changes
        .onChange(of: hydrationManager.dailyTotal) { oldValue, newValue in
            // Only recalculate if value actually changed
            if oldValue != newValue {
                updateProgressCache()
                checkAutoLoggedStatus()
            }
        }
    }
    
    private func checkAutoLoggedStatus() {
        isAutoLogged = OnboardingAutoLoggingService.shared.wasAutoLoggedToday(.hydration) && total > 0
    }
    
    // ✅ FIX: Add function to load CloudKit water data
    private func loadCloudKitWater() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let historicalManager = HistoricalHealthDataManager.shared
        // ✅ FIX: Use getActions() to access metadata
        let cloudKitActions = historicalManager.getActions(for: today)
        let waterActions = cloudKitActions.filter { $0.type == .water }
        
        // ✅ FIX: Read actual amount from metadata instead of estimating
        var totalWater = 0
        for action in waterActions {
            if let metadata = action.metadata,
               let amountString = metadata["amount"],
               let amount = Int(amountString) {
                totalWater += amount
            } else {
                // Fallback: estimate 250ml per action (for old data without amount)
                totalWater += 250
            }
        }
        cloudKitWater = totalWater
        
        if cloudKitWater > 0 {
            updateProgressCache() // Update progress with merged data
            AppLogger.debug("[WaterBottleFAB] Merged water: \(cloudKitWater)ml CloudKit + \(hydrationManager.dailyTotal)ml manager = \(total)ml total", category: .energy)
        }
    }
    
    // Helper function to update cache (called only from onAppear and onChange)
    private func updateProgressCache() {
        cachedDailyTotal = total // Use merged total
        let goal = Double(hydrationManager.getHydrationGoal())
        cachedProgress = goal > 0 ? Double(total) / goal : 0.0
    }

    // Accessibility value describing current progress
    private func getAccessibilityValue() -> String {
        let totalOz = total
        let goalOz = goal
        let percentage = Int(progress * 100)

        if goalOz > 0 {
            return "\(totalOz) of \(goalOz) fluid ounces consumed, \(percentage) percent of daily goal"
        } else {
            return "\(totalOz) fluid ounces consumed"
        }
    }
    
    private var waterFillColor: Color {
        if progress < 0.5 {
            return Color.cyan
        } else if progress < 1.0 {
            return Color.cyan
        } else {
            return Color.green
        }
    }
}

// MARK: - Preview
#Preview {
    WaterBottleFAB(onTap: {})
        .padding()
        .background(Color.gray.opacity(0.1))
}

