import SwiftUI
import Foundation

// MARK: - Analysis Card

struct AnalysisCard: View {
    let title: String
    let icon: String
    let iconColor: Color
    let analysis: Any
    var showAutoLogging: Bool = false
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header
            HStack {
                Image(systemName: icon)
                    .foregroundColor(iconColor)
                    .font(.title3)
                
                Text(title)
                    .font(.headline)
                    .foregroundColor(.primary)
                
                if showAutoLogging {
                    // Auto Logging Tag
                    HStack(spacing: 4) {
                        Image(systemName: "arrow.triangle.2.circlepath")
                            .font(.caption2)
                        Text("Auto Logging")
                            .font(.caption2)
                            .fontWeight(.medium)
                    }
                    .foregroundColor(.blue)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.blue.opacity(0.1))
                    .cornerRadius(6)
                }
                
                Spacer()
            }
            
            // Content based on analysis type
            if let sleepAnalysis = analysis as? SleepAnalysis {
                SleepAnalysisContent(analysis: sleepAnalysis)
            } else if let lightAnalysis = analysis as? LightExposureAnalysis {
                LightExposureAnalysisContent(analysis: lightAnalysis)
            } else if let postMealAnalysis = analysis as? PostMealActivityAnalysis {
                PostMealAnalysisContent(analysis: postMealAnalysis)
            } else if let exerciseAnalysis = analysis as? ExerciseAnalysis {
                ExerciseAnalysisContent(analysis: exerciseAnalysis)
            }
        }
        .padding(16)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
}

// MARK: - Analysis Content Views

struct SleepAnalysisContent: View {
    let analysis: SleepAnalysis
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Average: \(String(format: "%.1f", analysis.averageHours)) hours")
                    .font(.subheadline)
                    .foregroundColor(.black)
                
                Spacer()
                
                Text(analysis.quality.capitalized)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(qualityColor(analysis.quality))
                    .cornerRadius(8)
            }
            
            if let continuity = analysis.sleepContinuityPercent {
                HStack {
                    Text("Sleep Continuity")
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.7))
                    Spacer()
                    Text("\(Int(round(continuity * 100)))%")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(continuity >= 0.90 ? .green : .orange)
                }
            }
            
            if !analysis.recommendations.isEmpty {
                ForEach(analysis.recommendations, id: \.self) { recommendation in
                    Text("• \(recommendation)")
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.7))
                }
            }
        }
    }
    
    private func qualityColor(_ quality: String) -> Color {
        switch quality.lowercased() {
        case "good": return .green
        case "moderate": return .orange
        default: return .red
        }
    }
}

struct LightExposureAnalysisContent: View {
    let analysis: LightExposureAnalysis
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Average: \(String(format: "%.0f", analysis.averageMorningMinutes)) min")
                    .font(.subheadline)
                    .foregroundColor(.black)
                
                Spacer()
                
                Text(analysis.quality.capitalized)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(qualityColor(analysis.quality))
                    .cornerRadius(8)
            }
            
            if !analysis.recommendations.isEmpty {
                ForEach(analysis.recommendations, id: \.self) { recommendation in
                    Text("• \(recommendation)")
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.7))
                }
            }
        }
    }
    
    private func qualityColor(_ quality: String) -> Color {
        switch quality.lowercased() {
        case "excellent": return .green
        case "good": return .blue
        case "moderate": return .yellow
        case "poor": return .orange
        default: return .red
        }
    }
}

struct PostMealAnalysisContent: View {
    let analysis: PostMealActivityAnalysis
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Activity Ratio: \(String(format: "%.2f", analysis.averageStepRatio))")
                        .font(.subheadline)
                        .foregroundColor(.black)
                    
                    Text("Steps after meals vs. baseline")
                        .font(.caption2)
                        .foregroundColor(.black.opacity(0.6))
                }
                
                Spacer()
                
                Text(analysis.dominantBehavior.description)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(behaviorColor(analysis.dominantBehavior))
                    .cornerRadius(8)
            }
            
            Text("Active meals: \(analysis.activeMealCount) out of total meals")
                .font(.caption)
                .foregroundColor(.black.opacity(0.7))
            
            if !analysis.recommendations.isEmpty {
                ForEach(analysis.recommendations, id: \.self) { recommendation in
                    Text("• \(recommendation)")
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.7))
                }
            }
        }
    }
    
    private func behaviorColor(_ behavior: PostMealBehaviorType) -> Color {
        switch behavior {
        case .active: return .green
        case .neutral: return .blue
        case .sedentary: return .orange
        }
    }
}

struct ExerciseAnalysisContent: View {
    let analysis: ExerciseAnalysis
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Average: \(analysis.weeklyFrequency) workout\(analysis.weeklyFrequency == 1 ? "" : "s") per week")
                    .font(.subheadline)
                    .foregroundColor(.black)
                
                Spacer()
                
                Text(analysis.averageIntensity.capitalized)
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(intensityColor(analysis.averageIntensity))
                    .cornerRadius(8)
            }
            
            if !analysis.recommendations.isEmpty {
                ForEach(analysis.recommendations, id: \.self) { recommendation in
                    Text("• \(recommendation)")
                        .font(.caption)
                        .foregroundColor(.black.opacity(0.7))
                }
            }
        }
    }
    
    private func intensityColor(_ intensity: String) -> Color {
        switch intensity.lowercased() {
        case "vigorous": return .red
        case "moderate": return .orange
        case "light": return .blue
        default: return .gray
        }
    }
}








