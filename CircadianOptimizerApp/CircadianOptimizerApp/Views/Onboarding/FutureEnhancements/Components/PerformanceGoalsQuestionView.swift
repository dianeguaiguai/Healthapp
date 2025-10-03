import Foundation
import SwiftUI

// MARK: - Performance Goals Question View
struct PerformanceGoalsQuestionView: View {
    @Binding var profile: PerformanceGoals
    @State private var selectedGoals: Set<String> = []
    
    private let goalOptions = [
        ("productivity", "Productivity", "brain.head.profile"),
        ("focus", "Focus & Concentration", "target"),
        ("energy", "Energy Management", "bolt.fill"),
        ("sleep", "Better Sleep", "bed.double.fill"),
        ("stress", "Stress Reduction", "heart.circle"),
        ("creativity", "Creativity", "lightbulb.fill")
    ]
    
    var body: some View {
        VStack(spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("What do you want to optimize?")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                
                Text("Select your primary goals")
                    .font(.title2)
                    .fontWeight(.bold)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
                ForEach(goalOptions, id: \.0) { goal in
                    GoalCard(
                        icon: goal.2,
                        title: goal.1,
                        isSelected: selectedGoals.contains(goal.0),
                        action: {
                            toggleGoal(goal.0)
                        }
                    )
                }
            }
            
            if !selectedGoals.isEmpty {
                VStack(spacing: 8) {
                    Text("Selected: \(selectedGoals.count) goal\(selectedGoals.count == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    
                    if selectedGoals.count > 1 {
                        Text("You can select multiple goals to optimize")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(.top, 8)
            }
        }
        .onAppear {
            selectedGoals = Set(profile.secondaryGoals)
        }
    }
    
    private func toggleGoal(_ goalId: String) {
        if selectedGoals.contains(goalId) {
            selectedGoals.remove(goalId)
        } else {
            selectedGoals.insert(goalId)
        }
        
        profile.secondaryGoals = Array(selectedGoals)
        if let first = selectedGoals.first {
            profile.primaryGoal = first
        }
    }
}
