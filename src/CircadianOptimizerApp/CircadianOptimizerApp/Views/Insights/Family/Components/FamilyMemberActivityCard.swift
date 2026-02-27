import SwiftUI

// MARK: - Family Member Activity Card
/// Card displaying a family member's activity and energy curve
struct FamilyMemberActivityCard: View {
    let member: FamilyMemberActivity
    let onNudge: (HealthActionType) -> Void
    let onLeaveFamily: (() -> Void)?
    let onRemoveMember: (() -> Void)?
    
    private let currentHour = Calendar.current.component(.hour, from: Date())
    private let staleThreshold: TimeInterval = 15 * 60
    
    var body: some View {
        VStack(spacing: 12) {
            // Member header
            HStack {
                HStack(spacing: 8) {
                    Text(member.avatar)
                        .font(.system(size: 36))
                    
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(member.name)
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundColor(.primary)
                            
                            if member.isCurrentUser {
                                Text("You")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.purple)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 2)
                                    .background(Color.purple.opacity(0.1))
                                    .cornerRadius(8)
                            }
                        }
                        
                        HStack(spacing: 4) {
                            Text("\(member.totalActivities) activities today")
                                .font(.system(size: 12))
                                .foregroundColor(.secondary)
                            
                            // Show timezone indicator for members in different timezones
                            if member.isInDifferentTimeZone {
                                Text("(\(member.memberLocalTimeString) \(member.timeZoneAbbreviation))")
                                    .font(.system(size: 10))
                                    .foregroundColor(.blue.opacity(0.7))
                            }
                        }
                        
                        if !member.isCurrentUser {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(isStale ? Color.orange : Color.green)
                                    .frame(width: 6, height: 6)
                                Text(lastUpdatedText)
                                    .font(.system(size: 10))
                                    .foregroundColor(isStale ? .orange : .secondary)
                            }
                        }
                    }
                }
                
                Spacer()
                
                // Leave Family button (only for current user)
                if member.isCurrentUser, let onLeaveFamily = onLeaveFamily {
                    Button(action: {
                        onLeaveFamily()
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .font(.system(size: 12))
                            Text("Leave")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(.red)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(Color.red.opacity(0.1))
                        .cornerRadius(8)
                    }
                } else if !member.isCurrentUser {
                    Menu {
                        Section("Send Nudge") {
                            Button(action: { onNudge(.water) }) {
                                Label("Drink Water", systemImage: "drop.fill")
                            }
                            Button(action: { onNudge(.meals) }) {
                                Label("Eat a Meal", systemImage: "fork.knife")
                            }
                            Button(action: { onNudge(.exercise) }) {
                                Label("Exercise", systemImage: "figure.run")
                            }
                            Button(action: { onNudge(.sleep) }) {
                                Label("Get Some Rest", systemImage: "moon.fill")
                            }
                        }
                        
                        if let onRemoveMember = onRemoveMember {
                            Section {
                                Button(role: .destructive, action: { onRemoveMember() }) {
                                    Label("Remove from Family", systemImage: "person.badge.minus")
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: member.needsNudge != nil ? "bell.badge.fill" : "bell.fill")
                                .font(.system(size: 12))
                            Text("Nudge")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .foregroundColor(Color(red: 0.96, green: 0.62, blue: 0.04))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            LinearGradient(
                                colors: [
                                    Color(red: 1.0, green: 0.93, blue: 0.8),
                                    Color(red: 1.0, green: 0.95, blue: 0.6)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(16)
                    }
                }
            }
            
            // Canvas energy curve (using same style as EnergyEvolutionChart - always blue)
            // Use the member's timezone for correct predicted/actual split
            EnergyCurveWithActionsCanvas(
                energyData: member.energyCurve.map { point in
                    // Ensure timestamp is set — use member's timezone for correct "today" detection
                    if point.timestamp == nil {
                        let memberCal = member.memberCalendar
                        let today = Date()
                        let hourDate = memberCal.date(bySettingHour: point.hour, minute: 0, second: 0, of: today) ?? today
                        return EnergyPoint(hour: point.hour, energy: point.energy, timestamp: hourDate)
                    }
                    return point
                },
                actions: member.activities,
                color: .blue, // Always use blue to match EnergyEvolutionChart
                memberTimeZone: member.memberTimeZone
            )
            
            // Today's summary
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Text("💧")
                    Text("\(member.waterCount)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                HStack(spacing: 4) {
                    Text("🍽️")
                    Text("\(member.mealCount)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                HStack(spacing: 4) {
                    Text("💪")
                    Text("\(member.workoutCount)")
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                }
                
                Spacer()
                
                if let nudge = member.needsNudge {
                    HStack(spacing: 4) {
                        Text("⚠️")
                        Text(nudge.message)
                            .font(.system(size: 11))
                            .foregroundColor(Color(red: 0.96, green: 0.62, blue: 0.04))
                    }
                }
            }
        }
        .padding(16)
        .background(Color.white)
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.gray.opacity(0.2), lineWidth: 2)
        )
        .padding(.horizontal, 16)
    }
    
    private var isStale: Bool {
        guard let lastUpdated = member.lastUpdated else { return true }
        return Date().timeIntervalSince(lastUpdated) > staleThreshold
    }
    
    private var lastUpdatedText: String {
        guard let lastUpdated = member.lastUpdated else { return "No recent sync yet" }
        
        let seconds = Int(Date().timeIntervalSince(lastUpdated))
        if seconds < 60 { return "Updated just now" }
        
        let minutes = seconds / 60
        if minutes < 60 { return "Updated \(minutes)m ago" }
        
        let hours = minutes / 60
        if hours < 24 { return "Updated \(hours)h ago" }
        
        let days = hours / 24
        return "Updated \(days)d ago"
    }
}

// MARK: - Preview
struct FamilyMemberActivityCard_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            VStack {
                ForEach(FamilyMemberActivity.mockFamilyData()) { member in
                    FamilyMemberActivityCard(
                        member: member,
                        onNudge: { _ in },
                        onLeaveFamily: nil,
                        onRemoveMember: nil
                    )
                }
            }
        }
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}

