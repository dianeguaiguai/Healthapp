import SwiftUI
import Foundation

// MARK: - Widget Design System
/// Ocean-themed design system matching the main app's visual style
/// White text on ocean gradient backgrounds for readability

struct KawaiiDesign {

    // MARK: - Color Palette (Ocean Theme - matches main app)
    struct Colors {
        // Ocean background gradient colors (from ColorExtensions.swift)
        static let oceanTop = Color(red: 26/255, green: 188/255, blue: 156/255).opacity(0.3)     // aquaTurquoise @ 30%
        static let oceanMid = Color(red: 41/255, green: 128/255, blue: 185/255).opacity(0.4)      // crystalBlue @ 40%
        static let oceanBottom = Color(red: 52/255, green: 73/255, blue: 94/255).opacity(0.5)     // oceanDeep @ 50%

        // Text colors (white/light for ocean background)
        static let primaryText = Color.white
        static let secondaryText = Color.white.opacity(0.75)
        static let tertiaryText = Color.white.opacity(0.55)

        // Energy score ring colors (vivid, matches main app thermal scale)
        static let energyHigh = Color(red: 0.2, green: 0.78, blue: 0.45)            // Vivid green
        static let energyGood = Color(red: 0.4, green: 0.82, blue: 0.35)            // Lime green
        static let energyMedium = Color(red: 0.95, green: 0.72, blue: 0.25)         // Warm gold
        static let energyLow = Color(red: 0.95, green: 0.5, blue: 0.3)              // Warm orange
        static let energyCritical = Color(red: 0.92, green: 0.35, blue: 0.4)        // Soft red

        // Pillar bar colors (saturated, matching main app)
        static let timingBar = Color(red: 0.35, green: 0.6, blue: 0.95)             // Blue
        static let batteryBar = Color(red: 0.95, green: 0.6, blue: 0.25)            // Orange
        static let sparkBar = Color(red: 0.9, green: 0.35, blue: 0.65)              // Pink/magenta (matches app)

        // Pillar bar track (translucent white on ocean)
        static let barTrack = Color.white.opacity(0.2)

        // Focus countdown colors
        static let focusAccent = Color.white
        static let focusBackground = Color.white.opacity(0.12)
        static let focusProgressTrack = Color.white.opacity(0.15)

        // Decorative
        static let softShadow = Color.black.opacity(0.1)
        static let glowWhite = Color.white.opacity(0.3)
    }

    // MARK: - Mascot Expressions
    struct Mascot {
        enum Expression: String, CaseIterable {
            case energetic = "✨"
            case happy = "😊"
            case neutral = "😌"
            case tired = "😔"
            case exhausted = "😴"
            case focused = "🎯"

            static func from(energyScore: Double, isInFocus: Bool = false) -> Expression {
                if isInFocus { return .focused }
                switch energyScore {
                case 5...: return .energetic
                case 4..<5: return .happy
                case 3..<4: return .neutral
                case 2..<3: return .tired
                default: return .exhausted
                }
            }
        }

        static let smallSize: CGFloat = 20
        static let mediumSize: CGFloat = 28
        static let largeSize: CGFloat = 36
    }

    // MARK: - Typography (rounded for friendly feel, white text)
    struct Typography {
        static let tinyFont = Font.system(size: 9, weight: .medium, design: .rounded)
        static let smallFont = Font.system(size: 10, weight: .medium, design: .rounded)
        static let bodyFont = Font.system(size: 12, weight: .semibold, design: .rounded)
        static let titleFont = Font.system(size: 16, weight: .bold, design: .rounded)
        static let heroFont = Font.system(size: 22, weight: .bold, design: .rounded)
        static let pillarLabel = Font.system(size: 9, weight: .semibold, design: .rounded)
        static let pillarValue = Font.system(size: 9, weight: .bold, design: .rounded)
        static let motivationalText = Font.system(size: 9, weight: .medium, design: .rounded)
        static let countdownFont = Font.system(size: 18, weight: .bold, design: .rounded)
    }

    // MARK: - Spacing & Layout
    struct Layout {
        static let tinyPadding: CGFloat = 2
        static let smallPadding: CGFloat = 4
        static let mediumPadding: CGFloat = 8
        static let largePadding: CGFloat = 12
        static let xlargePadding: CGFloat = 16

        static let ringLineWidth: CGFloat = 6
        static let pillarBarHeight: CGFloat = 4
        static let pillarBarCornerRadius: CGFloat = 2

        static let smallCornerRadius: CGFloat = 8
        static let mediumCornerRadius: CGFloat = 12
        static let largeCornerRadius: CGFloat = 16
    }

    // MARK: - Animation Constants
    struct Animation {
        static let gentle = SwiftUI.Animation.easeInOut(duration: 0.6)
        static let bounce = SwiftUI.Animation.spring(response: 0.8, dampingFraction: 0.6)
        static let quick = SwiftUI.Animation.easeOut(duration: 0.3)
        static let slow = SwiftUI.Animation.easeInOut(duration: 1.2)
        static let ringFill = SwiftUI.Animation.easeOut(duration: 1.0)
        static let mascotBounce = SwiftUI.Animation.spring(response: 0.5, dampingFraction: 0.7)
        static let energyPulse = SwiftUI.Animation.easeInOut(duration: 2.0).repeatForever(autoreverses: true)
    }

    // MARK: - Helper Functions

    static func energyColor(for score: Double) -> Color {
        switch score {
        case 5...: return Colors.energyHigh
        case 4..<5: return Colors.energyGood
        case 3..<4: return Colors.energyMedium
        case 2..<3: return Colors.energyLow
        default: return Colors.energyCritical
        }
    }

    /// Kawaii face based on energy percentage
    static func kawaiiface(for percentage: Int) -> String {
        switch percentage {
        case 80...:   return "(^_^)"
        case 60..<80: return "(^-^)"
        case 40..<60: return "(-_-)"
        case 20..<40: return "(._. )"
        default:      return "(x_x)"
        }
    }
}

// MARK: - Focus Countdown Styling
extension KawaiiDesign {
    struct FocusCountdown {
        static let backgroundColor = Colors.focusBackground
        static let progressColor = Colors.focusAccent
        static let textColor = Colors.primaryText
        static let cornerRadius: CGFloat = Layout.mediumCornerRadius
    }
}
