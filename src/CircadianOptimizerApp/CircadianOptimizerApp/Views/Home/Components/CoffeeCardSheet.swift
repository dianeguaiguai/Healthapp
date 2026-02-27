import SwiftUI

// MARK: - Coffee Card Sheet
/// Sheet showing coffee guidance and logging when Coffee FAB is tapped
struct CoffeeCardSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var currentTime = Date()
    @ObservedObject private var coffeeManager = CoffeeManager.shared
    
    // Timer to update current time for real-time updates
    let timer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()
    @State private var showCoffeeSchedule = false
    @State private var showCoffeeLoggedSuccess = false
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 0) {
                    CoffeeGuidanceCard(
                        currentTime: currentTime,
                        showSchedule: $showCoffeeSchedule,
                        showLoggedSuccess: $showCoffeeLoggedSuccess
                    )
                    .padding(.horizontal, 16)
                    .padding(.top, 20)
                }
            }
            .navigationTitle("Coffee Guidance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") { 
                        dismiss() 
                    }
                }
            }
            .onReceive(timer) { _ in
                currentTime = Date()
            }
            .onAppear {
                currentTime = Date()
            }
            .sheet(isPresented: $showCoffeeSchedule) {
                CoffeeTimingGuideModal()
            }
        }
    }
}

// MARK: - Coffee Guidance Card
struct CoffeeGuidanceCard: View {
    let currentTime: Date
    @Binding var showSchedule: Bool
    @Binding var showLoggedSuccess: Bool
    @ObservedObject private var coffeeManager = CoffeeManager.shared
    
    var body: some View {
        GlassContainer(depth: .deep, cornerRadius: 16, waterTheme: true) {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .top) {
                    // Coffee icon
                    ZStack {
                        Circle()
                            .fill(Color.brown.opacity(0.2))
                            .frame(width: 50, height: 50)
                        
                        Image(systemName: "cup.and.saucer.fill")
                            .font(.title2)
                            .foregroundColor(.brown)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("☕ Coffee Intake")
                            .font(.title2.bold())
                            .foregroundColor(.primary)
                        
                        Text("Optimize your caffeine timing")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                
                Divider()
                
                // Today's count
                todayCountSection
                
                Divider()
                
                // Optimal window
                optimalWindowSection
                
                Divider()
                
                // Today's logged coffees
                todaysLoggedCoffeesSection
                
                Divider()
                
                // Action buttons
                HStack(spacing: 12) {
                    Button(action: {
                        HapticManager.shared.impact(style: .medium)
                        HapticManager.shared.notification(type: .success)
                        coffeeManager.logCoffee()
                        
                        withAnimation(.easeInOut(duration: 0.3)) {
                            showLoggedSuccess = true
                        }
                        
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
                            withAnimation(.easeInOut(duration: 0.3)) {
                                showLoggedSuccess = false
                            }
                        }
                    }) {
                        HStack {
                            Image(systemName: "plus.circle.fill")
                            Text("Log Coffee")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(showLoggedSuccess ? Color.green : Color.brown)
                        .cornerRadius(10)
                    }
                    
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        showSchedule = true
                    }) {
                        HStack {
                            Text("View Schedule")
                            Image(systemName: "arrow.right.circle.fill")
                        }
                        .font(.subheadline)
                        .fontWeight(.semibold)
                        .foregroundColor(.brown)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.brown.opacity(0.15))
                        .cornerRadius(10)
                    }
                }
            }
            .padding(20)
        }
    }
    
    private var todayCountSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Today's Coffee")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(coffeeManager.getTodayCoffeeCount())")
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundColor(.brown)
            }
            
            if coffeeManager.getTodayCoffeeCount() >= CoffeeConstants.maxDailyCups {
                Text("⚠️ You've reached the recommended daily limit")
                    .font(.caption)
                    .foregroundColor(.orange)
            } else {
                Text("Recommended: Up to \(CoffeeConstants.maxDailyCups) cups per day")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private var optimalWindowSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Optimal Coffee Window")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.secondary)
            
            if let window = coffeeManager.getOptimalCoffeeWindow() {
                let formatter = DateFormatterCache.hourMinute
                let windowText = "\(formatter.string(from: window.start)) - \(formatter.string(from: window.end))"
                
                Text(windowText)
                    .font(.title3)
                    .fontWeight(.semibold)
                    .foregroundColor(.brown)
                
                let isInWindow = currentTime >= window.start && currentTime <= window.end
                if isInWindow {
                    Text("✅ Good time for coffee")
                        .font(.caption)
                        .foregroundColor(.green)
                } else if currentTime < window.start {
                    Text("⏰ Wait until \(formatter.string(from: window.start))")
                        .font(.caption)
                        .foregroundColor(.orange)
                } else {
                    Text("⚠️ Too late - may affect sleep")
                        .font(.caption)
                        .foregroundColor(.orange)
                }
            } else {
                Text("Set your wake and sleep times in settings")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
    
    private var todaysLoggedCoffeesSection: some View {
        let todaysCoffees = coffeeManager.getCoffeeLogs(for: Date())
        
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Today's Log")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(todaysCoffees.count)")
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundColor(.brown)
            }
            
            if todaysCoffees.isEmpty {
                Text("No coffee logged today")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .italic()
            } else {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(todaysCoffees.suffix(5)) { coffee in
                        HStack {
                            Image(systemName: "cup.and.saucer.fill")
                                .font(.caption)
                                .foregroundColor(.brown)
                                .frame(width: 16)
                            
                            Text("Coffee")
                                .font(.caption)
                                .foregroundColor(.primary)
                            
                            Spacer()
                            
                            Text(formatCoffeeTime(coffee.timestamp))
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                    
                    if todaysCoffees.count > 5 {
                        Text("+ \(todaysCoffees.count - 5) more")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .italic()
                    }
                }
            }
        }
    }
    
    private func formatCoffeeTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}

// MARK: - Coffee Timing Guide Modal
struct CoffeeTimingGuideModal: View {
    @Environment(\.dismiss) var dismiss
    @ObservedObject private var coffeeManager = CoffeeManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Optimal Coffee Timing")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                        
                        Text("Maximize energy and minimize sleep disruption")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    
                    // Optimal window
                    if let window = coffeeManager.getOptimalCoffeeWindow() {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Best Time Window")
                                .font(.headline)
                            
                            HStack {
                                VStack(alignment: .leading) {
                                    Text("Start")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(DateFormatterCache.hourMinute.string(from: window.start))
                                        .font(.title3)
                                        .fontWeight(.bold)
                                }
                                
                                Spacer()
                                
                                Image(systemName: "arrow.right")
                                    .foregroundColor(.secondary)
                                
                                Spacer()
                                
                                VStack(alignment: .trailing) {
                                    Text("End")
                                        .font(.caption)
                                        .foregroundColor(.secondary)
                                    Text(DateFormatterCache.hourMinute.string(from: window.end))
                                        .font(.title3)
                                        .fontWeight(.bold)
                                }
                            }
                            .padding()
                            .background(Color.brown.opacity(0.1))
                            .cornerRadius(12)
                            
                            Text("• Start: 1.5 hours after waking (allows cortisol to peak naturally)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text("• End: 6 hours before sleep (prevents sleep disruption)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 24)
                    }
                    
                    // Guidelines
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Guidelines")
                            .font(.headline)
                            .padding(.horizontal, 24)
                        
                        GuideRow(
                            icon: "sunrise.fill",
                            title: "Morning Boost",
                            description: "Best time is 1.5-3 hours after waking. This aligns with your natural cortisol peak."
                        )
                        
                        GuideRow(
                            icon: "moon.zzz.fill",
                            title: "Avoid Late Afternoon",
                            description: "Stop 6 hours before bedtime. Caffeine has a 5-6 hour half-life."
                        )
                        
                        GuideRow(
                            icon: "number.circle.fill",
                            title: "Limit Intake",
                            description: "Stick to 2-3 cups per day for optimal energy without tolerance buildup."
                        )
                    }
                    .padding(.horizontal, 24)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundColor(.primaryRed)
                }
            }
        }
    }
}

// MARK: - Guide Row
private struct GuideRow: View {
    let icon: String
    let title: String
    let description: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundColor(.brown)
                .frame(width: 30)
            
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                
                Text(description)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 24)
    }
}

