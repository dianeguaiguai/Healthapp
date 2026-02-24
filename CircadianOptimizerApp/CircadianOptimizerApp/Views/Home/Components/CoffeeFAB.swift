import SwiftUI

// MARK: - Coffee FAB
/// Floating action button showing coffee intake count
struct CoffeeFAB: View {
    @ObservedObject private var coffeeManager = CoffeeManager.shared
    let onTap: () -> Void
    
    @State private var cloudKitCoffee: Int = 0 // ✅ FIX: Cache CloudKit coffee count
    
    // ✅ FIX: Merge CloudKit + manager for todayCount
    private var todayCount: Int {
        let managerCount = coffeeManager.todayCount
        return managerCount + cloudKitCoffee
    }
    
    @State private var isAutoLogged = false
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 2) {
                ZStack {
                    // Background circle
                    Circle()
                        .fill(Color.brown.opacity(0.15))
                        .frame(width: 32, height: 32)
                    
                    // Coffee cup icon
                    Image(systemName: "cup.and.saucer.fill")
                        .foregroundColor(.brown)
                        .font(.system(size: 14))
                    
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
                
                // Small label showing count
                Text("\(todayCount)")
                    .font(.system(size: 8))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .buttonStyle(.plain)
        .onAppear {
            loadCloudKitCoffee() // ✅ FIX: Load CloudKit data on appear
            checkAutoLoggedStatus()
        }
        .onChange(of: coffeeManager.todayCount) { _, _ in
            checkAutoLoggedStatus()
        }
    }
    
    private func checkAutoLoggedStatus() {
        isAutoLogged = OnboardingAutoLoggingService.shared.wasAutoLoggedToday(.coffee) && todayCount > 0
    }
    
    // ✅ FIX: Add function to load CloudKit coffee data
    private func loadCloudKitCoffee() {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let historicalManager = HistoricalHealthDataManager.shared
        let cloudKitActions = historicalManager.getHealthActions(for: today)
        let coffeeActions = cloudKitActions.filter { $0.type == .coffee }
        
        cloudKitCoffee = coffeeActions.count
        
        if cloudKitCoffee > 0 {
            AppLogger.debug("[CoffeeFAB] Merged coffee: \(cloudKitCoffee) CloudKit + \(coffeeManager.todayCount) manager = \(todayCount) total", category: .energy)
        }
    }
}

// MARK: - Preview
#Preview {
    CoffeeFAB(onTap: {})
        .padding()
        .background(Color.gray.opacity(0.1))
}

