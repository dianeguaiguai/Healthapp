//
//  FamilyModeView.swift
//  The Nurture Interface - Family Mode
//
//  Family mode with member activity curves, challenges, and nudge functionality
//  BACKEND: Connect to family API endpoints
//

import SwiftUI

struct FamilyModeView: View {
    // MARK: - State
    @State private var showInviteModal = false
    @State private var familyMembers: [FamilyMemberActivity] = FamilyMemberActivity.mockFamilyData()
    @State private var challenges: [FamilyChallenge] = []
    
    // MARK: - Backend Integration Points
    // TODO: Replace with ViewModel
    // @StateObject private var familyViewModel: FamilyModeViewModel
    
    var body: some View {
        VStack(spacing: 24) {
            // Header with invite button
            headerSection
            
            // Family activity curves
            familyActivitySection
            
            // Challenges carousel
            if !challenges.isEmpty {
                challengesSection
            }
            
            // Invite section (if no family members)
            if familyMembers.count <= 1 {
                inviteSection
            }
        }
    }
    
    // MARK: - Header Section
    private var headerSection: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("Family Mode")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)
                
                Text("\(familyMembers.count) member\(familyMembers.count != 1 ? "s" : "") connected")
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button(action: {
                showInviteModal = true
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "person.badge.plus")
                        .font(.system(size: 14, weight: .semibold))
                    
                    Text("Invite")
                        .font(.system(size: 14, weight: .semibold))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    LinearGradient(
                        colors: [Color.blue, Color.blue.opacity(0.8)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(20)
                .shadow(color: Color.blue.opacity(0.4), radius: 8, y: 2)
            }
        }
        .padding(.horizontal, 16)
    }
    
    // MARK: - Family Activity Section
    private var familyActivitySection: some View {
        VStack(spacing: 12) {
            Text("Today's Activity")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
            
            VStack(spacing: 12) {
                ForEach(familyMembers) { member in
                    FamilyMemberActivityCard(
                        member: member,
                        onNudge: { nudgeType in
                            handleNudge(memberId: member.id, type: nudgeType)
                        }
                    )
                }
            }
        }
    }
    
    // MARK: - Challenges Section
    private var challengesSection: some View {
        VStack(spacing: 16) {
            HStack {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.orange)
                
                Text("Family Challenges")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.primary)
                
                Spacer()
            }
            .padding(.horizontal, 16)
            
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(challenges) { challenge in
                        ChallengeCard(challenge: challenge)
                    }
                }
                .padding(.horizontal, 16)
            }
        }
    }
    
    // MARK: - Invite Section
    private var inviteSection: some View {
        VStack(spacing: 16) {
            Text("🌟")
                .font(.system(size: 48))
            
            Text("Invite Your Family")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.primary)
            
            Text("Track health goals together and motivate each other!")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            
            Button(action: {
                showInviteModal = true
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "person.2.fill")
                    Text("Send Invite")
                }
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 24)
                .padding(.vertical, 14)
                .background(
                    LinearGradient(
                        colors: [Color.blue, Color.purple],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .cornerRadius(24)
                .shadow(color: Color.blue.opacity(0.4), radius: 12, y: 4)
            }
        }
        .padding(32)
        .background(
            RoundedRectangle(cornerRadius: 24)
                .fill(
                    LinearGradient(
                        colors: [
                            Color.blue.opacity(0.05),
                            Color.purple.opacity(0.05)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 24)
                        .strokeBorder(
                            LinearGradient(
                                colors: [Color.blue.opacity(0.3), Color.purple.opacity(0.3)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ),
                            lineWidth: 2
                        )
                )
        )
        .padding(.horizontal, 16)
    }
    
    // MARK: - Actions
    private func handleNudge(memberId: String, type: HealthActionType) {
        // BACKEND: Send nudge notification to family member
        print("Sending nudge to \(memberId) for \(type.displayName)")
        
        // TODO: Call API
        // familyViewModel.sendNudge(to: memberId, type: type)
    }
}

// MARK: - Family Member Activity Card
struct FamilyMemberActivityCard: View {
    let member: FamilyMemberActivity
    let onNudge: (HealthActionType) -> Void
    
    private let currentHour = Calendar.current.component(.hour, from: Date())
    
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
                        
                        Text("\(member.totalActivities) activities today")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
                
                // Nudge button
                if let nudge = member.needsNudge, !member.isCurrentUser {
                    Button(action: {
                        onNudge(nudge.type)
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "bell.fill")
                                .font(.system(size: 12))
                            Text("Remind")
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
            
            // Canvas energy curve
            FamilyMemberEnergyCurve(
                energyCurve: member.energyCurve,
                activities: member.activities,
                color: member.swiftUIColor,
                currentHour: currentHour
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
}

// MARK: - Family Member Energy Curve
struct FamilyMemberEnergyCurve: View {
    let energyCurve: [EnergyPoint]
    let activities: [HealthAction]
    let color: Color
    let currentHour: Int
    
    var body: some View {
        Canvas { context, size in
            let padding = EdgeInsets(top: 20, leading: 40, bottom: 30, trailing: 40)
            let chartWidth = size.width - padding.leading - padding.trailing
            let chartHeight = size.height - padding.top - padding.bottom
            
            // Draw grid
            drawGrid(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight)
            
            // Draw time markers
            drawTimeMarkers(context: context, size: size, padding: padding, chartWidth: chartWidth)
            
            // Draw curve
            drawCurve(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight)
            
            // Draw current time indicator
            drawCurrentTimeIndicator(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight)
            
            // Draw activity icons
            drawActivities(context: context, size: size, padding: padding, chartWidth: chartWidth, chartHeight: chartHeight)
        }
        .frame(height: 120)
    }
    
    private func drawGrid(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat) {
        var gridPath = Path()
        for i in 0...4 {
            let y = padding.top + (chartHeight / 4) * CGFloat(i)
            gridPath.move(to: CGPoint(x: padding.leading, y: y))
            gridPath.addLine(to: CGPoint(x: padding.leading + chartWidth, y: y))
        }
        context.stroke(gridPath, with: .color(Color(red: 0.9, green: 0.91, blue: 0.92)), lineWidth: 1)
    }
    
    private func drawTimeMarkers(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat) {
        for hour in [0, 6, 12, 18, 24] {
            let x = padding.leading + (chartWidth * CGFloat(hour)) / 24
            
            var labelContext = context
            labelContext.translateBy(x: x, y: size.height - 10)
            
            let text = Text("\(hour)h")
                .font(.system(size: 10))
                .foregroundColor(Color(red: 0.61, green: 0.64, blue: 0.69))
            
            labelContext.draw(text, at: .zero, anchor: .center)
        }
    }
    
    private func drawCurve(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat) {
        guard !energyCurve.isEmpty else { return }
        
        var curvePath = Path()
        
        for (index, point) in energyCurve.enumerated() {
            let x = padding.leading + (chartWidth * CGFloat(point.hour)) / 24
            let y = padding.top + chartHeight - (chartHeight * CGFloat(point.energy)) / 100
            
            if index == 0 {
                curvePath.move(to: CGPoint(x: x, y: y))
            } else {
                curvePath.addLine(to: CGPoint(x: x, y: y))
            }
        }
        
        context.stroke(
            curvePath,
            with: .color(color),
            style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)
        )
    }
    
    private func drawCurrentTimeIndicator(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat) {
        let x = padding.leading + (chartWidth * CGFloat(currentHour)) / 24
        
        var indicatorPath = Path()
        indicatorPath.move(to: CGPoint(x: x, y: padding.top))
        indicatorPath.addLine(to: CGPoint(x: x, y: padding.top + chartHeight))
        
        context.stroke(
            indicatorPath,
            with: .color(Color(red: 0.39, green: 0.40, blue: 0.95)),
            style: StrokeStyle(lineWidth: 2, dash: [5, 5])
        )
    }
    
    private func drawActivities(context: GraphicsContext, size: CGSize, padding: EdgeInsets, chartWidth: CGFloat, chartHeight: CGFloat) {
        for activity in activities {
            let x = padding.leading + (chartWidth * CGFloat(activity.time)) / 24
            
            // Find energy at this hour
            let energyPoint = energyCurve.first(where: { $0.hour == activity.time }) ?? energyCurve.first ?? EnergyPoint(hour: 0, energy: 50)
            let y = padding.top + chartHeight - (chartHeight * CGFloat(energyPoint.energy)) / 100
            
            // Draw circle background
            var circlePath = Path()
            circlePath.addEllipse(in: CGRect(x: x - 12, y: y - 12, width: 24, height: 24))
            
            context.fill(circlePath, with: .color(.white))
            context.stroke(circlePath, with: .color(color), lineWidth: 2)
            
            // Draw icon
            var iconContext = context
            iconContext.translateBy(x: x, y: y)
            
            let text = Text(activity.icon)
                .font(.system(size: 16))
            
            iconContext.draw(text, at: .zero, anchor: .center)
        }
    }
}

// MARK: - Challenge Card
struct ChallengeCard: View {
    let challenge: FamilyChallenge
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(challenge.emoji)
                    .font(.system(size: 32))
                
                Spacer()
                
                Text("\(challenge.progressPercentage)%")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.green)
            }
            
            Text(challenge.title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(.primary)
            
            Text(challenge.description)
                .font(.system(size: 13))
                .foregroundColor(.secondary)
                .lineLimit(2)
            
            // Progress bar
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.gray.opacity(0.2))
                        .frame(height: 8)
                    
                    RoundedRectangle(cornerRadius: 4)
                        .fill(
                            LinearGradient(
                                colors: [Color.green, Color.green.opacity(0.7)],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: geometry.size.width * challenge.progress, height: 8)
                }
            }
            .frame(height: 8)
            
            HStack {
                Image(systemName: "person.2.fill")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                
                Text("\(challenge.participants.count) participating")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
        }
        .padding(16)
        .frame(width: 260)
        .background(Color.white)
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.1), radius: 8, y: 4)
    }
}

// MARK: - Preview
struct FamilyModeView_Previews: PreviewProvider {
    static var previews: some View {
        ScrollView {
            FamilyModeView()
        }
        .background(Color(red: 0.98, green: 0.98, blue: 0.99))
    }
}
