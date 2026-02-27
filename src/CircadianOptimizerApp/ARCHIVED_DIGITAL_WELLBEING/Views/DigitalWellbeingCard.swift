//
//  DigitalWellbeingCard.swift
//  CircadianOptimizerApp
//
//  Created by AI Assistant
//

import SwiftUI

struct DigitalWellbeingCard: View {
    @ObservedObject private var analytics = InterventionAnalytics.shared
    @ObservedObject private var userPreferences = UserPreferencesManager.shared
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 20) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Digital Wellbeing")
                            .font(.headline)
                            .fontWeight(.semibold)
                        
                        Text("Manage distracting apps and smart alerts")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Image(systemName: "shield.checkered")
                        .font(.title2)
                        .foregroundColor(.blue)
                }
                
                // Settings / Management only
                VStack(spacing: 16) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .font(.title3)
                            .foregroundColor(.yellow)
                        
                        Text("Configure which apps to monitor and enable smart prompts to protect your peak focus times.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    NavigationLink(destination: DigitalWellbeingSettingsView().environmentObject(DistractionManager.shared)) {
                        HStack {
                            Text("Manage Tracked Apps")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                            Spacer()
                            Image(systemName: "arrow.right")
                        }
                        .padding(.vertical, 12)
                        .padding(.horizontal, 16)
                        .background(Color.blue.opacity(0.1))
                        .foregroundColor(.blue)
                        .cornerRadius(10)
                    }
                    
                    if !userPreferences.distractingApps.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("Currently Tracked")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            
                            AppChipFlowLayout(spacing: 8) {
                                ForEach(userPreferences.distractingApps, id: \.self) { app in
                                    Text(app)
                                        .font(.caption)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 6)
                                        .background(Color(.systemGray5))
                                        .cornerRadius(12)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
    }
}

// MARK: - Supporting Views

struct InterventionStatRow: View {
    let label: String
    let value: String
    
    var body: some View {
        HStack {
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.semibold)
                .foregroundColor(.primary)
        }
    }
}

struct InterventionInsightRow: View {
    let insight: InterventionInsight
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: insight.icon)
                .font(.body)
                .foregroundColor(insight.iconColor)
                .frame(width: 20)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(insight.title)
                    .font(.subheadline)
                    .fontWeight(.medium)
                
                Text(insight.message)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

// MARK: - App Chip Flow Layout


// MARK: - Preview

#Preview {
    ScrollView {
        VStack(spacing: 16) {
            DigitalWellbeingCard()
                .padding()
        }
    }
    .background(Color(.systemGroupedBackground))
}

