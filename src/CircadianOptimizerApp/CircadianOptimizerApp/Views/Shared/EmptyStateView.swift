//
//  EmptyStateView.swift
//  CircadianOptimizerApp
//
//  Created for Enhanced Onboarding - Phase 1.2
//  Reusable empty state component with guidance and actions
//

import SwiftUI

struct RichEmptyStateView: View {
    let icon: String
    let title: String
    let subtitle: String
    var suggestedTimes: [(time: String, reason: String)]? = nil
    var progress: (current: Int, total: Int)? = nil
    var quickTips: [String]? = nil
    var primaryAction: (() -> Void)? = nil
    var primaryButtonText: String? = nil
    var secondaryAction: (() -> Void)? = nil
    var secondaryButtonText: String? = nil
    
    var body: some View {
        VStack(spacing: 24) {
            Spacer()
            
            // Icon
            Image(systemName: icon)
                .font(.system(size: 60))
                .foregroundColor(.primaryRed.opacity(0.6))
            
            // Text content
            VStack(spacing: 12) {
                Text(title)
                    .font(.title2)
                    .fontWeight(.bold)
                    .multilineTextAlignment(.center)
                
                Text(subtitle)
                    .font(.body)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            
            // Progress bar (if provided)
            if let progress = progress {
                VStack(spacing: 8) {
                    ProgressView(value: Double(progress.current), total: Double(progress.total))
                        .tint(.primaryRed)
                        .scaleEffect(y: 1.5)
                    
                    Text("\(progress.current) of \(progress.total) completed")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                .padding(.horizontal, 48)
                .padding(.top, 8)
            }
            
            // Suggested times (if provided)
            if let suggestedTimes = suggestedTimes, !suggestedTimes.isEmpty {
                VStack(spacing: 12) {
                    Text("Suggested Times")
                        .font(.headline)
                        .padding(.top, 8)
                    
                    ForEach(suggestedTimes.indices, id: \.self) { index in
                        SuggestedTimeRow(
                            time: suggestedTimes[index].time,
                            reason: suggestedTimes[index].reason
                        )
                    }
                }
                .padding(.horizontal, 24)
            }
            
            // Quick tips (if provided)
            if let quickTips = quickTips, !quickTips.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(quickTips, id: \.self) { tip in
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: "lightbulb.fill")
                                .foregroundColor(.yellow)
                                .font(.caption)
                            
                            Text(tip)
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            Spacer()
                        }
                    }
                }
                .padding(16)
                .background(Color(.systemGray6))
                .cornerRadius(12)
                .padding(.horizontal, 24)
            }
            
            // Action buttons
            VStack(spacing: 12) {
                if let primaryAction = primaryAction, let primaryButtonText = primaryButtonText {
                    Button(action: primaryAction) {
                        Text(primaryButtonText)
                            .fontWeight(.semibold)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color.primaryRed)
                            .foregroundColor(.white)
                            .cornerRadius(12)
                    }
                }
                
                if let secondaryAction = secondaryAction, let secondaryButtonText = secondaryButtonText {
                    Button(action: secondaryAction) {
                        Text(secondaryButtonText)
                            .fontWeight(.medium)
                            .frame(maxWidth: .infinity)
                            .padding()
                            .background(Color(.systemGray6))
                            .foregroundColor(.primary)
                            .cornerRadius(12)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Suggested Time Row

struct SuggestedTimeRow: View {
    let time: String
    let reason: String
    
    var body: some View {
        HStack(spacing: 16) {
            // Time
            VStack(alignment: .leading, spacing: 2) {
                Text(time)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text(reason)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            // Quick add button
            Image(systemName: "plus.circle.fill")
                .font(.title2)
                .foregroundColor(.primaryRed)
        }
        .padding(12)
        .background(Color(.systemGray6))
        .cornerRadius(8)
    }
}

// MARK: - Previews

#Preview("Basic Empty State") {
    RichEmptyStateView(
        icon: "calendar.badge.plus",
        title: "No focus blocks yet",
        subtitle: "Let's create your first focus block and start learning your energy patterns.",
        primaryAction: {},
        primaryButtonText: "Create First Block"
    )
}

#Preview("With Progress") {
    RichEmptyStateView(
        icon: "brain.head.profile",
        title: "Building your energy profile...",
        subtitle: "Complete 3 more focus blocks to unlock your first personalized insight",
        progress: (current: 2, total: 5),
        quickTips: [
            "Tip: Provide energy feedback after each block for better predictions",
            "Tip: Add context tags to understand what affects your energy"
        ],
        primaryAction: {},
        primaryButtonText: "Create Focus Block"
    )
}

#Preview("With Suggested Times") {
    RichEmptyStateView(
        icon: "calendar",
        title: "No blocks scheduled today",
        subtitle: "Based on your energy profile, here are optimal times to create focus blocks:",
        suggestedTimes: [
            (time: "9:00 AM", reason: "Peak energy for deep work"),
            (time: "2:00 PM", reason: "Good for creative tasks"),
            (time: "4:00 PM", reason: "Administrative work window")
        ],
        primaryAction: {},
        primaryButtonText: "Schedule Now"
    )
}

