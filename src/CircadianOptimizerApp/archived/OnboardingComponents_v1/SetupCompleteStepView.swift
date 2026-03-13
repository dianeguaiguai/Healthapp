//
//  SetupCompleteStepView.swift
//  CircadianOptimizerApp
//
//  Created for Enhanced Onboarding - Post-Setup Celebration
//  Shows completion celebration and what to expect next
//

import SwiftUI

struct SetupCompleteStepView: View {
    let onStartApp: () -> Void
    
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
                // Celebration Header
                VStack(spacing: 20) {
                    // Success Icon with Animation
                    ZStack {
                        Circle()
                            .fill(Color.green.opacity(0.15))
                            .frame(width: 120, height: 120)
                        
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 80))
                            .foregroundColor(.green)
                    }
                    
                    VStack(spacing: 12) {
                        Text("Setup Complete!")
                            .font(.largeTitle)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        
                        Text("Your personalized energy profile is ready")
                            .font(.title3)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 40)
                
                // What's Next Section
                VStack(spacing: 20) {
                    Text("Here's what happens next...")
                        .font(.headline)
                        .foregroundColor(.primary)
                    
                    VStack(spacing: 16) {
                        NextStepCard(
                            icon: "brain.head.profile",
                            iconColor: .blue,
                            title: "Start Your First Focus Block",
                            description: "Complete a 25-minute focus session and rate your energy"
                        )
                        
                        NextStepCard(
                            icon: "chart.line.uptrend.xyaxis",
                            iconColor: .green,
                            title: "Unlock Insights",
                            description: "After 3 blocks, see your first personalized insights"
                        )
                        
                        NextStepCard(
                            icon: "sparkles",
                            iconColor: .purple,
                            title: "Get Smarter Over Time",
                            description: "AI learns your patterns and suggests optimal schedules"
                        )
                    }
                }
                .padding(.horizontal, 24)
                
                // Quick Win Callout
                HStack(spacing: 12) {
                    Image(systemName: "star.fill")
                        .foregroundColor(.yellow)
                        .font(.title2)
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Quick Win")
                            .font(.headline)
                            .foregroundColor(.primary)
                        
                        Text("Complete 3 focus blocks to unlock your first insight")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                }
                .padding(16)
                .background(Color.yellow.opacity(0.1))
                .cornerRadius(12)
                .padding(.horizontal, 24)
                
                // Start App Button
                Button(action: onStartApp) {
                    HStack(spacing: 8) {
                        Text("Continue")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Image(systemName: "arrow.right.circle.fill")
                            .font(.title3)
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.primaryRed)
                    .cornerRadius(12)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 40)
            }
        }
        .background(Color(UIColor.systemBackground))
    }
}

// MARK: - Next Step Card

struct NextStepCard: View {
    let icon: String
    let iconColor: Color
    let title: String
    let description: String
    
    var body: some View {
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
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            
            Spacer()
        }
        .padding(16)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Preview

#Preview {
    SetupCompleteStepView(
        onStartApp: {}
    )
}
