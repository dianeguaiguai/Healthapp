//
//  SoloWeeklyView.swift
//  The Nurture Interface - Solo Mode Weekly View
//
//  Main solo mode view with week-at-a-glance and daily deep dive
//  BACKEND: Connect to API for week data retrieval
//

import SwiftUI

struct SoloWeeklyView: View {
    // MARK: - State
    @State private var selectedDay: Int = 0
    @State private var weekData: WeekData = WeekData.mockData() // TODO: Replace with API data
    
    // MARK: - Backend Integration Point
    // TODO: Inject ViewModel or DataService
    // @StateObject private var viewModel: SoloModeViewModel
    
    var body: some View {
        VStack(spacing: 24) {
            // Week at a Glance
            weekAtGlanceSection
            
            // Daily Deep Dive
            dailyDeepDiveSection
            
            // Week Insights
            weekInsightsSection
        }
    }
    
    // MARK: - Week at a Glance Section
    private var weekAtGlanceSection: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Your Week at a Glance")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.primary)
                    
                    Text("168-hour energy journey")
                        .font(.system(size: 14))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                // Date badge
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.system(size: 14))
                        .foregroundColor(Color(red: 0.06, green: 0.73, blue: 0.51))
                    
                    Text("Dec 9 - Dec 15")
                        .font(.system(size: 14))
                        .foregroundColor(.primary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Color.white)
                .cornerRadius(20)
            }
            
            // Continuous week curve
            WeekContinuousCurveCanvas(weekData: weekData)
            
            // Week summary cards
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(weekData.days.enumerated()), id: \.offset) { index, day in
                        DaySummaryCard(
                            day: day,
                            isSelected: selectedDay == index,
                            onTap: {
                                withAnimation(.spring(response: 0.3)) {
                                    selectedDay = index
                                }
                            }
                        )
                    }
                }
            }
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.95, green: 0.99, blue: 0.96),
                    Color(red: 0.93, green: 0.98, blue: 0.94),
                    Color(red: 0.89, green: 0.97, blue: 0.93)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(24)
        .shadow(color: Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.2), radius: 12, y: 4)
    }
    
    // MARK: - Daily Deep Dive Section
    private var dailyDeepDiveSection: some View {
        VStack(spacing: 16) {
            // Header with navigation
            HStack {
                Text("Daily Deep Dive")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)
                
                Spacer()
                
                HStack(spacing: 8) {
                    // Previous button
                    Button(action: {
                        withAnimation(.spring(response: 0.3)) {
                            selectedDay = (selectedDay - 1 + weekData.days.count) % weekData.days.count
                        }
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.primary)
                            .frame(width: 40, height: 40)
                            .background(Color.white)
                            .cornerRadius(20)
                            .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
                    }
                    
                    // Next button
                    Button(action: {
                        withAnimation(.spring(response: 0.3)) {
                            selectedDay = (selectedDay + 1) % weekData.days.count
                        }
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
            }
            
            // Featured day card - Family Mode Style
            DailyDetailCard(day: weekData.days[selectedDay])
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.99, green: 0.95, blue: 0.99),
                    Color(red: 0.99, green: 0.93, blue: 0.96),
                    Color(red: 1.0, green: 0.95, blue: 0.93)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(24)
        .shadow(color: Color.purple.opacity(0.2), radius: 12, y: 4)
    }
    
    // MARK: - Week Insights Section
    private var weekInsightsSection: some View {
        VStack(spacing: 16) {
            // Header
            HStack(spacing: 12) {
                Image(systemName: "chart.line.uptrend.xyaxis")
                    .font(.system(size: 20))
                    .foregroundColor(Color(red: 0.96, green: 0.62, blue: 0.04))
                
                Text("This Week's Insights")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)
                
                Spacer()
            }
            
            // Insights grid
            LazyVGrid(columns: [
                GridItem(.flexible(), spacing: 16),
                GridItem(.flexible(), spacing: 16)
            ], spacing: 16) {
                InsightCard(
                    emoji: "🏆",
                    title: "Best Day",
                    value: "\(weekData.bestDay?.day ?? "N/A") - \(weekData.bestDay?.avgEnergy ?? 0)%",
                    subtitle: "Keep up that routine!",
                    color: .green
                )
                
                InsightCard(
                    emoji: "📊",
                    title: "Week Average",
                    value: "\(weekData.weekAverage)%",
                    subtitle: "Overall energy level",
                    color: .purple
                )
                
                InsightCard(
                    emoji: "💧",
                    title: "Hydration",
                    value: "\(weekData.totalWaterIntake) glasses",
                    subtitle: "This week total",
                    color: .blue
                )
                
                InsightCard(
                    emoji: "💪",
                    title: "Active Days",
                    value: "\(weekData.activeDays)/7",
                    subtitle: "Days with workouts",
                    color: .green
                )
            }
        }
        .padding(24)
        .background(
            LinearGradient(
                colors: [
                    Color(red: 1.0, green: 0.98, blue: 0.93),
                    Color(red: 0.99, green: 0.95, blue: 0.87)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .cornerRadius(24)
        .shadow(color: Color(red: 0.96, green: 0.62, blue: 0.04).opacity(0.2), radius: 12, y: 4)
    }
}

// MARK: - Day Summary Card
struct DaySummaryCard: View {
    let day: DayData
    let isSelected: Bool
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            VStack(spacing: 6) {
                Text(day.emoji)
                    .font(.system(size: 32))
                
                Text(day.day)
                    .font(.system(size: 12))
                    .foregroundColor(isSelected ? .white : .secondary)
                
                Text("\(day.avgEnergy)%")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(isSelected ? .white : .primary)
                
                Text("\(day.totalActions) acts")
                    .font(.system(size: 10))
                    .foregroundColor(isSelected ? .white.opacity(0.8) : .secondary)
            }
            .frame(width: 80)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isSelected ? Color(red: 0.06, green: 0.73, blue: 0.51) : Color.white)
                    .shadow(
                        color: isSelected ? Color(red: 0.06, green: 0.73, blue: 0.51).opacity(0.4) : Color.black.opacity(0.1),
                        radius: isSelected ? 8 : 4,
                        y: 2
                    )
            )
        }
        .buttonStyle(PlainButtonStyle())
        .scaleEffect(isSelected ? 1.05 : 1.0)
        .animation(.spring(response: 0.3), value: isSelected)
    }
}

// MARK: - Daily Detail Card (Family Mode Style)
struct DailyDetailCard: View {
    let day: DayData
    
    private var energyColor: Color {
        if day.avgEnergy >= 65 {
            return Color(red: 0.06, green: 0.73, blue: 0.51) // Green
        } else if day.avgEnergy >= 50 {
            return Color(red: 0.96, green: 0.62, blue: 0.04) // Orange
        } else {
            return Color(red: 0.94, green: 0.27, blue: 0.27) // Red
        }
    }
    
    var body: some View {
        VStack(spacing: 12) {
            // Header - Family Mode Style
            HStack {
                HStack(spacing: 8) {
                    Text(day.emoji)
                        .font(.system(size: 36))
                    
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(day.day)
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundColor(.primary)
                            
                            Text("You")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.purple)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(Color.purple.opacity(0.1))
                                .cornerRadius(8)
                        }
                        
                        Text("\(day.totalActions) activities today")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Energy")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    
                    Text("\(day.avgEnergy)%")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundColor(.purple)
                }
            }
            
            // Canvas energy curve with actions
            EnergyCurveWithActionsCanvas(
                energyData: day.energyData,
                actions: day.actions,
                color: energyColor
            )
            
            // Today's summary - Family Mode Style
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Text("💧")
                    Text("\(day.waterCount)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                HStack(spacing: 4) {
                    Text("🍽️")
                    Text("\(day.mealCount)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                HStack(spacing: 4) {
                    Text("💪")
                    Text("\(day.workoutCount)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.white.opacity(0.8))
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(Color.purple.opacity(0.3), lineWidth: 2)
                )
        )
    }
}

// MARK: - Insight Card
struct InsightCard: View {
    let emoji: String
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(emoji)
                .font(.system(size: 24))
            
            Text(title)
                .font(.system(size: 16))
                .foregroundColor(.primary)
            
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(color)
            
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.white)
        .cornerRadius(16)
    }
}

// MARK: - Preview
struct SoloWeeklyView_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            SoloWeeklyView()
                .padding()
        }
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}
