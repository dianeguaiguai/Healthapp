import SwiftUI

// MARK: - Solo Monthly View Content
/// Content component for monthly overview
struct SoloMonthlyViewContent: View {
    let monthlyData: MonthlyData
    let viewModel: SoloModeViewModel
    @State private var showAIChat = false
    
    var body: some View {
        VStack(spacing: 24) {
            // Header with month navigation
            monthHeader
            
            // Monthly Summary
            monthlySummarySection
            
            // Weekly Breakdown
            weeklyBreakdownSection
        }
    }
    
    // MARK: - Month Header
    
    private var monthHeader: some View {
        HStack {
            Button(action: {
                viewModel.loadPreviousMonth()
            }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 40, height: 40)
                    .background(Color.white)
                    .cornerRadius(20)
                    .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
            }
            
            Spacer()
            
            VStack(spacing: 4) {
                Text("Monthly Overview")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)
                
                Text(monthString(from: monthlyData.month))
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button(action: {
                viewModel.loadNextMonth()
            }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                    .frame(width: 40, height: 40)
                    .background(Color.white)
                    .cornerRadius(20)
                    .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
            }
        }
        .padding(24)
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
    }
    
    // MARK: - Monthly Summary Section
    
    private var monthlySummarySection: some View {
        VStack(spacing: 16) {
            Text("Monthly Summary")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            HStack(spacing: 16) {
                // Monthly Average Card
                VStack(spacing: 12) {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 32))
                        .foregroundColor(.purple)
                    
                    Text("Monthly Average")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                    
                    Text("\(Int(monthlyData.monthlyAverage))%")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(.purple)
                    
                    Text("Overall energy level")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(Color.white)
                .cornerRadius(16)
                .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
                
                // Total Actions Card
                VStack(spacing: 12) {
                    Image(systemName: "target")
                        .font(.system(size: 32))
                        .foregroundColor(.blue)
                    
                    Text("Total Actions")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundColor(.secondary)
                    
                    Text("\(monthlyData.totalActions)")
                        .font(.system(size: 36, weight: .bold))
                        .foregroundColor(.blue)
                    
                    Text("Health actions this month")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(20)
                .background(Color.white)
                .cornerRadius(16)
                .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
            }
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.95, green: 0.99, blue: 0.96),
                    Color(red: 0.93, green: 0.98, blue: 0.94)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(24)
        .shadow(color: Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.2), radius: 12, y: 4)
    }
    
    // MARK: - Weekly Breakdown Section
    
    private var weeklyBreakdownSection: some View {
        VStack(spacing: 16) {
            Text("Weekly Breakdown")
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            VStack(spacing: 12) {
                ForEach(Array(monthlyData.weeks.enumerated()), id: \.offset) { index, week in
                    weeklyBreakdownRow(week: week, weekNumber: index + 1)
                }
            }
        }
        .padding(24)
        .background(Color.white)
        .cornerRadius(24)
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
        .sheet(isPresented: $showAIChat) {
            AIChatView()
        }
    }
    
    private func weeklyBreakdownRow(week: WeekData, weekNumber: Int) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Week \(weekNumber)")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)
                
                Text(dateRangeString(from: week.startDate, to: week.endDate))
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Show "Ask AI" button for week 2 (as per design), or energy % for others
            if weekNumber == 2 {
                Button(action: {
                    showAIChat = true
                }) {
                    HStack(spacing: 6) {
                        Image(systemName: "brain.head.profile")
                            .font(.system(size: 14))
                        Text("Ask AI")
                            .font(.system(size: 14, weight: .semibold))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(
                        LinearGradient(
                            colors: [Color.blue, Color.blue.opacity(0.8)],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .cornerRadius(20)
                }
            } else {
                Text("\(Int(week.weekAverage))%")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.purple)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 16)
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
        .cornerRadius(12)
    }
    
    // MARK: - Helpers
    
    private func monthString(from date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM yyyy"
        return formatter.string(from: date)
    }
    
    private func dateRangeString(from startDate: Date, to endDate: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        let start = formatter.string(from: startDate)
        let end = formatter.string(from: endDate)
        return "\(start) - \(end)"
    }
}

