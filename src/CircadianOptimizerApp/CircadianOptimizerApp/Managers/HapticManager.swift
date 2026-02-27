import UIKit

// MARK: - Haptic Manager
// Provides haptic feedback functionality throughout the app

class HapticManager {
    static let shared = HapticManager()

    func impact(style: UIImpactFeedbackGenerator.FeedbackStyle) {
        let generator = UIImpactFeedbackGenerator(style: style)
        generator.impactOccurred()
    }

    func notification(type: UINotificationFeedbackGenerator.FeedbackType) {
        let generator = UINotificationFeedbackGenerator()
        generator.notificationOccurred(type)
    }
    
    // MARK: - Convenience Methods
    
    func playSuccess() {
        notification(type: .success)
    }
    
    func playWarning() {
        notification(type: .warning)
    }
    
    func playError() {
        notification(type: .error)
    }
    
    // MARK: - Feature-Specific Haptics
    
    /// Gentle haptic for progress nudges (subtle, non-intrusive)
    func playProgressNudge() {
        impact(style: .light)
    }
    
    /// Haptic for distraction logging (medium impact)
    func playDistractionLogged() {
        impact(style: .medium)
    }
}
