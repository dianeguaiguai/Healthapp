import Foundation
import SwiftUI

/// Data processing view shown during onboarding to display progress
struct OnboardingDataProcessingView: View {
    @ObservedObject private var preloader = OnboardingDataPreloader.shared
    @State private var hasCompleted = false
    
    let onComplete: () -> Void
    let onBack: () -> Void
    
    var body: some View {
        VStack(spacing: 0) {
            // Header
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    Button(action: {
                        HapticManager.shared.impact(style: .light)
                        onBack()
                    }) {
                        Image(systemName: "chevron.left")
                            .font(.title3)
                            .foregroundColor(.primary)
                    }
                    
                    Spacer()
                }
                
                VStack(alignment: .leading, spacing: 8) {
                    Text("Processing Your Data")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    
                    Text("Analyzing your health patterns and calculating your energy profile")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
            
            // Main Content
            VStack(spacing: 40) {
                Spacer()
                
                // Circular Progress Indicator
                ZStack {
                    // Background circle
                    Circle()
                        .stroke(Color.gray.opacity(0.2), lineWidth: 8)
                        .frame(width: 120, height: 120)
                    
                    // Progress circle
                    Circle()
                        .trim(from: 0, to: preloader.preloadProgress)
                        .stroke(
                            Color.primaryRed,
                            style: StrokeStyle(lineWidth: 8, lineCap: .round)
                        )
                        .frame(width: 120, height: 120)
                        .rotationEffect(.degrees(-90))
                        .animation(.easeInOut(duration: 0.3), value: preloader.preloadProgress)
                    
                    // Percentage text
                    VStack(spacing: 4) {
                        Text("\(Int(preloader.preloadProgress * 100))%")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(.primary)
                        
                        if hasCompleted {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.title2)
                                .foregroundColor(.green)
                        }
                    }
                }
                
                // Current step text
                VStack(spacing: 12) {
                    Text(preloader.currentStep)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 40)
                    
                    if hasCompleted {
                        Text("Ready to go!")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                }
                
                Spacer()
            }
            .padding(.horizontal, 24)
        }
        .onAppear {
            startDataProcessing()
        }
    }
    
    private func startDataProcessing() {
        Task {
            do {
                // Start preloading data (this will update progress automatically)
                try await preloader.preloadAllData()
                
                // Mark as completed
                await MainActor.run {
                    hasCompleted = true
                    // Small delay to show completion state
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        onComplete()
                    }
                }
            } catch {
                AppLogger.error("[ONBOARDING] Data processing failed: \(error.localizedDescription)", category: .general)
                // Still complete onboarding even if processing fails
                await MainActor.run {
                    hasCompleted = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                        onComplete()
                    }
                }
            }
        }
    }
}

