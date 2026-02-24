import Foundation
import SwiftUI

enum HealthKitSheetMode {
    case sleep
    case exercise
    
    var step4Title: String {
        switch self {
        case .sleep:
            return "Set Sleep Analysis to ON"
        case .exercise:
            return "Set Active Energy to ON"
        }
    }
    
    var step4Icon: String {
        switch self {
        case .sleep:
            return "bed.double.fill"
        case .exercise:
            return "bolt.fill"
        }
    }
    
    var description: String {
        switch self {
        case .sleep:
            return "We need your sleep data from the Apple Health App in order to provide you with insights and accurate energy predictions. Follow the steps below to turn it on:"
        case .exercise:
            return "We need your exercise data from the Apple Health App to track workouts and optimize your energy patterns. Follow the steps below to turn it on:"
        }
    }
    
    func getDisplayStatus(for manager: HealthKitManager) -> HealthKitManager.HealthKitDisplayStatus {
        switch self {
        case .sleep:
            return manager.getHealthKitDisplayStatusSync()
        case .exercise:
            return manager.getActivityDisplayStatusSync()
        }
    }
}

struct HealthKitInfoSheet: View {
    @ObservedObject var healthKitManager: HealthKitManager
    @Environment(\.dismiss) var dismiss
    let mode: HealthKitSheetMode
    
    init(healthKitManager: HealthKitManager, mode: HealthKitSheetMode = .sleep) {
        self.healthKitManager = healthKitManager
        self.mode = mode
    }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    // Header
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "heart.circle.fill")
                            .font(.system(size: 60))
                            .foregroundColor(.primaryRed)

                        Text("Enable health data through settings")
                            .font(.title).bold()
                            .foregroundColor(.primary)

                        Text(mode.description)
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }

                    // Current Status
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Current Status")
                            .font(.headline)
                        
                        let displayStatus = mode.getDisplayStatus(for: healthKitManager)
                        
                        HStack(alignment: .top, spacing: 12) {
                            Image(systemName: displayStatus.iconName)
                                .foregroundColor(displayStatus.iconColor)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(displayStatus.description)
                                    .font(.subheadline).bold()
                                Text(displayStatus.subtitle)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .padding()
                        .background(displayStatus.backgroundColor)
                        .cornerRadius(12)
                    }
                    
                    // Step-by-Step Instructions (Rise Style)
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Setup Instructions")
                            .font(.headline)
                        
                        VStack(spacing: 12) {
                            HealthKitSetupStepRow(
                                stepNumber: 1,
                                icon: "gearshape.fill",
                                iconColor: .gray,
                                title: "Tap iPhone Settings"
                            )
                            
                            HealthKitSetupStepRow(
                                stepNumber: 2,
                                icon: "hand.raised.fill",
                                iconColor: .blue,
                                title: "Tap Privacy & Security"
                            )
                            
                            HealthKitSetupStepRow(
                                stepNumber: 3,
                                icon: "heart.fill",
                                iconColor: .red,
                                title: "Tap Health"
                            )
                            
                            HealthKitSetupStepRow(
                                stepNumber: 4,
                                icon: mode.step4Icon,
                                iconColor: .orange,
                                title: mode.step4Title
                            )
                            
                            HealthKitSetupStepRow(
                                stepNumber: 5,
                                icon: "heart.circle.fill",
                                iconColor: .primaryRed,
                                title: "Return to CircadianOptimizer"
                            )
                        }
                    }

                    // Enable Button (only show if manual mode - no HealthKit data)
                    let displayStatus = mode.getDisplayStatus(for: healthKitManager)
                    if displayStatus == .manual {
                        Button(action: {
                            if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(settingsUrl)
                            }
                        }) {
                            Text("GO TO SETTINGS")
                                .font(.headline)
                                .fontWeight(.bold)
                                .foregroundColor(.white)
                                .frame(maxWidth: .infinity)
                                .padding()
                                .background(Color.primaryRed)
                                .cornerRadius(12)
                        }
                        .padding(.vertical, 8)
                    }

                    // Support Link
                    Button(action: {
                        // Handle support contact
                    }) {
                        Text("Contact Support")
                            .font(.subheadline)
                            .foregroundColor(.primaryRed)
                    }
                    .padding(.vertical, 8)
                }
                .padding(24)
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}

struct HealthKitSetupStepRow: View {
    let stepNumber: Int
    let icon: String
    let iconColor: Color
    let title: String

    var body: some View {
        HStack(spacing: 16) {
            // Step number
            Text("\(stepNumber)")
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(width: 24, height: 24)
                .background(Color.primaryRed)
                .clipShape(Circle())
            
            // Icon
            Image(systemName: icon)
                .font(.title2)
                .foregroundColor(iconColor)
                .frame(width: 32, height: 32)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            
            // Title
            Text(title)
                .font(.subheadline)
                .foregroundColor(.primary)
            
            Spacer()
        }
        .padding(.vertical, 4)
    }
}

struct SettingsRedirectView: View {
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            VStack(spacing: 24) {
                Image(systemName: "gearshape.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.gray)
                
                Text("Redirecting to Settings")
                    .font(.title2)
                    .fontWeight(.bold)
                
                Text("You'll be taken to iOS Settings where you can enable HealthKit permissions for CircadianOptimizer.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
                
                Button("Open Settings") {
                    if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(settingsUrl)
                    }
                    dismiss()
                }
                .font(.headline)
                .fontWeight(.bold)
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding()
                .background(Color.primaryRed)
                .cornerRadius(12)
                .padding(.horizontal)
                
                Spacer()
            }
            .padding()
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
        }
    }
}
