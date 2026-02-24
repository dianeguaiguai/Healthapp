//
//  FirstWeekPreviewStepView.swift
//  CircadianOptimizerApp
//
//  Created for Enhanced Onboarding - Phase 1.1
//  Shows 4 value proposition cards including digital wellbeing feature
//

import SwiftUI

struct FirstWeekPreviewStepView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    var body: some View {
        VStack(spacing: 24) {
            // Header
            VStack(spacing: 12) {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 60))
                    .foregroundColor(.primaryRed)
                
                Text("Your First Week")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Here's what you'll experience as you build your energy profile")
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding(.top, 40)
            
            ScrollView {
                VStack(spacing: 16) {
                    // Value Proposition Cards
                    FeatureCard(
                        systemIcon: "brain.head.profile",
                        iconColor: .blue,
                        title: "Track Your Energy",
                        subtitle: "Complete focus blocks and rate your energy levels"
                    )
                    
                    FeatureCard(
                        systemIcon: "chart.line.uptrend.xyaxis",
                        iconColor: .green,
                        title: "Unlock Insights",
                        subtitle: "After 20 blocks, discover your peak productivity hours"
                    )
                    
                    FeatureCard(
                        systemIcon: "sparkles",
                        iconColor: .purple,
                        title: "Get Smarter Over Time",
                        subtitle: "AI learns your patterns and suggests optimal schedules"
                    )
                    
                    // Custom card with badge for optional feature
                    ValuePropCardWithBadge(
                        icon: "shield.fill",
                        iconColor: .primaryRed,
                        title: "Protect Your Peak Energy",
                        description: "Optional: Get gentle reminders to avoid distractions during high-energy hours",
                        badge: "Optional"
                    )
                    
                    // Learning Journey Timeline
                    LearningJourneyTimeline()
                        .padding(.top, 8)
                }
                .padding(.horizontal, 24)
            }
            
            Spacer()
            
            // Back and Continue Buttons - Fixed layout with proper safe area handling
            VStack(spacing: 0) {
                // Divider
                Rectangle()
                    .fill(Color.gray.opacity(0.2))
                    .frame(height: 1)
                
                HStack(spacing: 16) {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        HStack {
                            Image(systemName: "chevron.left")
                            Text("Back")
                        }
                        .font(.headline)
                        .foregroundColor(.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                        )
                    }
                    
                    Button(action: {
                        HapticManager.shared.notification(type: .success)
                        onNext()
                    }) {
                        HStack(spacing: 8) {
                            Text("Continue")
                            Image(systemName: "arrow.right.circle.fill")
                        }
                        .font(.headline)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.primaryRed)
                        )
                    }
                }
                .padding(.horizontal, 32)
                .padding(.top, 20)
                .padding(.bottom, 8)
                .background(Color(UIColor.systemBackground))
            }
        }
    }
}

// MARK: - Value Prop Card With Badge

struct ValuePropCardWithBadge: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    let badge: String
    
    var body: some View {
        CardView {
            HStack(spacing: 16) {
                // Icon
                ZStack {
                    Circle()
                        .fill(iconColor.opacity(0.15))
                        .frame(width: 44, height: 44)
                    
                    Image(systemName: icon)
                        .font(.system(size: 20))
                        .foregroundColor(iconColor)
                }
                
                // Content
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(title)
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text(badge)
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.blue)
                            .cornerRadius(8)
                    }
                    
                    Text(description)
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                
                Spacer()
            }
            .padding(16)
        }
    }
}

// MARK: - Learning Journey Timeline

struct LearningJourneyTimeline: View {
    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("Your Learning Journey")
                    .font(.headline)
                    .foregroundColor(.primary)
                Spacer()
            }
            .padding(.bottom, 16)
            
            // Timeline items
            TimelineItem(
                icon: "1.circle.fill",
                iconColor: .green,
                title: "Building Profile",
                subtitle: "0-19 blocks",
                description: "Complete your first blocks",
                isFirst: true
            )
            
            TimelineItem(
                icon: "2.circle.fill",
                iconColor: .blue,
                title: "Learning Patterns",
                subtitle: "20-99 blocks",
                description: "Unlock personalized insights",
                isFirst: false
            )
            
            TimelineItem(
                icon: "3.circle.fill",
                iconColor: .purple,
                title: "Expert Mode",
                subtitle: "100+ blocks",
                description: "Get AI-powered predictions",
                isFirst: false,
                isLast: true
            )
            
            // Quick win callout
            HStack(spacing: 12) {
                Image(systemName: "star.fill")
                    .foregroundColor(.yellow)
                    .font(.title2)
                
                VStack(alignment: .leading, spacing: 4) {
                    Text("Quick Win")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    Text("Complete 3 blocks to unlock your first insight")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            .padding(16)
            .background(Color.yellow.opacity(0.1))
            .cornerRadius(12)
            .padding(.top, 16)
        }
        .padding(16)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Timeline Item

struct TimelineItem: View {
    let icon: String
    let iconColor: Color
    let title: String
    let subtitle: String
    let description: String
    var isFirst: Bool = false
    var isLast: Bool = false
    
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            // Timeline line and icon
            VStack(spacing: 0) {
                if !isFirst {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 2, height: 20)
                }
                
                Image(systemName: icon)
                    .font(.title2)
                    .foregroundColor(iconColor)
                    .frame(width: 40, height: 40)
                    .background(Color(.systemBackground))
                
                if !isLast {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 2, height: 30)
                }
            }
            
            // Content
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text(subtitle)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
            .padding(.top, isFirst ? 0 : 20)
            
            Spacer()
        }
    }
}

// MARK: - Preview

#Preview {
    FirstWeekPreviewStepView(
        onNext: {},
        onBack: {}
    )
}

