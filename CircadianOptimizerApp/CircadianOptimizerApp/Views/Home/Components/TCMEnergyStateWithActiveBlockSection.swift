import Foundation
import SwiftUI

struct TCMEnergyStateWithActiveBlockSection: View {
    let currentTime: Date
    @ObservedObject var focusBlockManager: FocusBlockManager
    @State private var timeRemaining: TimeInterval = 0
    
    let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()
    
    private var activeBlock: FocusBlockManager.FocusBlock? {
        focusBlockManager.getActiveBlock()
    }
    
    var body: some View {
                    CardView {
            VStack(spacing: 20) {
                            HStack {
                    Label("Current TCM-Energy State", systemImage: "brain.head.profile")
                        .font(.headline)
                        .foregroundColor(.primaryRed)
                    Spacer()
                }
                
                HStack(spacing: 20) {
                    // Chinese Character Circle
                    ZStack {
                        Circle()
                            .fill(getCurrentEnergyColor())
                            .frame(width: 60, height: 60)
                        
                        Text(getCurrentTCMPhase().character)
                            .font(.title2)
                            .fontWeight(.bold)
                            .foregroundColor(.white)
                    }
                    
                    VStack(alignment: .leading, spacing: 4) {
                        Text(getCurrentTCMPhase().name)
                            .font(.title3)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        
                        Text(getCurrentTCMPhase().description)
                            .font(.subheadline)
                                    .foregroundColor(.secondary)
                            .lineLimit(2)
                        
                        // Energy level indicator
                        HStack(spacing: 4) {
                            Text("Energy:")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            Text(getCurrentEnergyLevel())
                                .font(.caption)
                                .fontWeight(.semibold)
                                .foregroundColor(getCurrentEnergyColor())
                        }
                        .padding(.top, 4)
                    }
                    
                                Spacer()
                            }

                // Active Focus Block with Countdown
                if let activeBlock = activeBlock {
                    VStack(spacing: 12) {
                            HStack {
                            Image(systemName: "play.circle.fill")
                                .foregroundColor(.green)
                                        .font(.title3)
                            
                            Text("Active Focus Block")
                                .font(.subheadline)
                                        .fontWeight(.semibold)
                                .foregroundColor(.primary)

                                Spacer()

                            Text(formatTimeRemaining(timeRemaining))
                                        .font(.title3)
                                .fontWeight(.bold)
                                .foregroundColor(.green)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            
                            Button(action: {
                                focusBlockManager.stopFocusBlock(withId: activeBlock.id)
                                HapticManager.shared.impact(style: .medium)
                            }) {
                                Image(systemName: "stop.fill")
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(.white)
                                    .frame(width: 32, height: 32)
                                    .background(Color.red)
                                    .clipShape(Circle())
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                        
                        HStack(spacing: 12) {
                            Image(systemName: activeBlock.type.icon)
                                .foregroundColor(.primaryRed)
                                .font(.title2)
                            
                            VStack(alignment: .leading, spacing: 2) {
                                Text(activeBlock.title)
                        .font(.headline)
                                    .foregroundColor(.primary)
                                
                                Text(activeBlock.tcmPhase)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                }

                                Spacer()

                            // Progress indicator
                            VStack(alignment: .trailing, spacing: 4) {
                                Text("\(Int(progressPercentage))%")
                                        .font(.caption)
                                        .fontWeight(.semibold)
                                    .foregroundColor(.secondary)
                                
                                ProgressView(value: progressPercentage, total: 100)
                                    .progressViewStyle(LinearProgressViewStyle(tint: .green))
                                    .frame(width: 60)
                            }
                        }
                    }
                    .padding(16)
                    .background(Color.green.opacity(0.1))
                    .cornerRadius(12)
                }
            }
            .padding(20)
        }
        .onReceive(timer) { _ in
            updateTimeRemaining()
        }
        .onAppear {
            updateTimeRemaining()
        }
    }
    
    private func updateTimeRemaining() {
        guard let activeBlock = activeBlock else {
            timeRemaining = 0
            return
        }
        let now = Date()
        // Use actualEndTime if the block was stopped early, otherwise use planned endTime
        let endTime = activeBlock.actualEndTime
        timeRemaining = max(0, endTime.timeIntervalSince(now))
    }
    
    private var progressPercentage: Double {
        guard let activeBlock = activeBlock else { return 0 }
        let totalDuration = activeBlock.duration
        let elapsed = totalDuration - timeRemaining
        return min(100, max(0, (elapsed / totalDuration) * 100))
    }
    
    private func formatTimeRemaining(_ timeInterval: TimeInterval) -> String {
        let hours = Int(timeInterval) / 3600
        let minutes = Int(timeInterval) % 3600 / 60
        let seconds = Int(timeInterval) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%02d:%02d", minutes, seconds)
        }
    }
    
    private func getCurrentTCMPhase() -> (character: String, name: String, description: String) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        switch hour {
        case 5..<7: return ("大", "Large Intestine Time", "Elimination and morning preparation")
        case 7..<9: return ("胃", "Stomach Time", "Best time for breakfast and digestion")
        case 9..<11: return ("脾", "Spleen Time", "Peak mental clarity and focus")
        case 11..<13: return ("心", "Heart Time", "Heart energy peaks, good for meetings")
        case 13..<15: return ("小", "Small Intestine Time", "Time for lunch and light activity")
        case 15..<17: return ("膀", "Bladder Time", "Optimal for deep work and study")
        case 17..<19: return ("肾", "Kidney Time", "Wind down and prepare for evening")
        case 19..<21: return ("心", "Pericardium Time", "Social time and light activities")
        case 21..<23: return ("三", "Triple Burner Time", "Begin sleep preparation")
        case 23, 0: return ("胆", "Gallbladder Time", "Decision making and planning")
        case 1..<3: return ("肝", "Liver Time", "Deep sleep and detoxification")
        case 3..<5: return ("肺", "Lung Time", "Breathing and oxygen circulation")
        default: return ("转", "Transition Phase", "Energy transition period")
        }
    }
    
    private func getCurrentEnergyLevel() -> String {
        let hour = Calendar.current.component(.hour, from: currentTime)
        return SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
    }
    
    private func getCurrentEnergyColor() -> Color {
        let hour = Calendar.current.component(.hour, from: currentTime)
        let energyLevel = SmartRecommendationEngine.getTCMEnergyLevel(for: hour)
        switch energyLevel {
        case "High": return .red                    // Peak Energy (75-100%)
        case "Medium-High": return .orange          // High Energy (50-75%)
        case "Medium": return .yellow               // Moderate Energy - Warm-neutral
        case "Medium-Low": return .cyan             // Low Energy - Cool-neutral
        case "Low": return .blue                    // Low Energy (0-25%)
        default: return .secondary
        }
    }
}
