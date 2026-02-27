import SwiftUI
import Foundation

// MARK: - Energy Score Ring Component
/// Shared energy score visualization using the Scientific energy system with box approach
/// Extracted from HabitatHeroCard for reuse across the app
struct EnergyScoreRing: View {
    let energyScore: Double // Raw energy score
    let size: CGFloat
    let onTap: (() -> Void)?

    init(energyScore: Double, size: CGFloat = 85, onTap: (() -> Void)? = nil) {
        self.energyScore = energyScore
        self.size = size
        self.onTap = onTap
    }

    // Box approach display logic (copied from HabitatHeroCard)
    private var energyDisplayInfo: (symbol: String?, score: Double?, color: Color, progress: Double) {
        let score = energyScore

        // ✅ DEBUG: Log only when verbose logging is enabled
        #if DEBUG
        if EnergyLogConfig.shared.logEnergyRing {
            AppLogger.info("🔍 [ENERGY_RING] Processing score: \(String(format: "%.3f", score))", category: .energy)
        }
        #endif
        
        // ✅ FIX: Use strict comparison with 0.0 to catch negative values
        if score < 0.0 {
            #if DEBUG
            if EnergyLogConfig.shared.logEnergyRing {
                AppLogger.info("🔴 [ENERGY_RING] Negative score detected: \(String(format: "%.3f", score)) - showing warning symbol", category: .energy)
            }
            #endif
            // ✅ FIX: When score is negative, show 0% progress and warning symbol only
            // The progress is 0.0 (not 0.1) to accurately reflect negative energy
            return ("⚠️", nil, Color.red.opacity(0.9), 0.0)
        } else if score > 6.0 {
            #if DEBUG
            if EnergyLogConfig.shared.logEnergyRing {
                AppLogger.info("🔥 [ENERGY_RING] High score: \(String(format: "%.3f", score)) - showing fire symbol", category: .energy)
            }
            #endif
            return ("🔥", nil, Color.yellow.opacity(0.9), 1.0)
        } else if score > 5.0 {
            #if DEBUG
            if EnergyLogConfig.shared.logEnergyRing {
                AppLogger.info("🚀 [ENERGY_RING] Superhuman score: \(String(format: "%.3f", score)) - showing rocket symbol", category: .energy)
            }
            #endif
            // ✅ FIX: Use linear conversion for consistency with convertEnergyScoreToPercentage
            let progress = min(1.0, score / 6.0) // Linear: score / 6.0, capped at 1.0
            return ("🚀", nil, Color.blue.opacity(0.9), progress)
        } else {
            // Normal range 0.0-5.0: show as percentage
            // ✅ FIX: Use standard 0-6 range for consistency with other components
            // Clamp score to 0 minimum to handle edge cases
            let clampedScore = max(0.0, score)
            let percentage = max(0, min(100, (clampedScore / 6.0) * 100)) // Map 0-6 to 0-100%
            // Progress: use 0.0 minimum (not 0.1) to accurately show low energy
            // Only use 0.1 minimum for very low positive scores (0-0.5) for visual clarity
            let progress = clampedScore < 0.5 ? max(0.05, clampedScore / 6.0) : min(1.0, clampedScore / 6.0)
            let color: Color = {
                switch clampedScore {
                case 4.0...: return .green
                case 3.0..<4.0: return .orange
                case 2.0..<3.0: return Color(red: 1.0, green: 0.6, blue: 0.2)
                default: return .red
                }
            }()
            #if DEBUG
            if EnergyLogConfig.shared.logEnergyRing {
                AppLogger.info("📊 [ENERGY_RING] Normal score: \(String(format: "%.3f", score)) → \(String(format: "%.0f", percentage))% (progress: \(String(format: "%.3f", progress)))", category: .energy)
            }
            #endif
            return (nil, percentage, color, progress)
        }
    }

    private var energyProgress: Double {
        energyDisplayInfo.progress
    }

    private var energyColor: Color {
        energyDisplayInfo.color
    }

    private var accessibilityEnergyLabel: String {
        let score = energyScore
        if score < 0.0 {
            return "Energy Score: Severe debt"
        } else if score < 1.0 {
            return "Energy Score: Crisis level"
        } else if score > 7.0 {
            return "Energy Score: Peak performance"
        } else if score > 5.0 {
            return "Energy Score: Superhuman level"
        } else {
            return "Energy Score: \(String(format: "%.1f", score)) out of 6"
        }
    }

    var body: some View {
        Group {
            if let onTap = onTap {
                Button(action: onTap) {
                    ringContent
                }
                .buttonStyle(.plain)
                .accessibilityLabel(accessibilityEnergyLabel)
                .accessibilityHint("Double tap to view detailed energy breakdown")
            } else {
                ringContent
                    .accessibilityLabel(accessibilityEnergyLabel)
            }
        }
    }

    private var ringContent: some View {
        ZStack {
            Circle()
                .stroke(energyColor.opacity(0.15), lineWidth: lineWidth)
                .frame(width: size, height: size)

            Circle()
                .trim(from: 0, to: energyProgress)
                .stroke(
                    AngularGradient(
                        gradient: Gradient(colors: [energyColor, energyColor.opacity(0.6)]),
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: size, height: size)
                .shadow(color: energyColor.opacity(0.25), radius: shadowRadius, x: 0, y: shadowOffset)
                .animation(.easeOut(duration: 0.9), value: energyProgress)

            VStack(spacing: 1) {
                // Box approach: Show symbol or number based on energy range
                if let symbol = energyDisplayInfo.symbol {
                    Text(symbol)
                        .font(.system(size: symbolSize))
                        .foregroundColor(.white)
                } else if let score = energyDisplayInfo.score {
                    Text(String(format: "%.0f%%", score))
                        .font(.system(size: textSize, weight: .bold))
                        .foregroundColor(.white)
                }

                Text("Energy")
                    .font(.caption2)
                    .foregroundColor(.white.opacity(0.8))
            }
        }
        .padding(.vertical, 1)
    }

    // Size-based styling
    private var lineWidth: CGFloat {
        size * 0.07 // 6/85 ≈ 0.07 for default size
    }

    private var symbolSize: CGFloat {
        size * 0.33 // 28/85 ≈ 0.33 for default size
    }

    private var textSize: CGFloat {
        size * 0.28 // 24/85 ≈ 0.28 for default size
    }

    private var shadowRadius: CGFloat {
        size * 0.07 // 6/85 ≈ 0.07 for default size
    }

    private var shadowOffset: CGFloat {
        size * 0.035 // 3/85 ≈ 0.035 for default size
    }
}

// MARK: - Preview
#Preview {
    VStack(spacing: 20) {
        HStack(spacing: 15) {
            EnergyScoreRing(energyScore: -0.5, size: 60)
            EnergyScoreRing(energyScore: 0.5, size: 60)
            EnergyScoreRing(energyScore: 2.5, size: 60)
            EnergyScoreRing(energyScore: 4.0, size: 60)
            EnergyScoreRing(energyScore: 6.5, size: 60)
            EnergyScoreRing(energyScore: 8.0, size: 60)
        }
        .padding()

        // Different sizes
        HStack(spacing: 15) {
            EnergyScoreRing(energyScore: 3.5, size: 40)
            EnergyScoreRing(energyScore: 3.5, size: 60)
            EnergyScoreRing(energyScore: 3.5, size: 85)
            EnergyScoreRing(energyScore: 3.5, size: 120)
        }
        .padding()
    }
}