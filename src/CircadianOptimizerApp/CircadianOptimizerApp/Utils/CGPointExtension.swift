import Foundation
import CoreGraphics
import UIKit

// MARK: - CGPoint Storage Extension
/// Extension to enable CGPoint persistence in UserDefaults via JSON encoding
extension CGPoint {

    /// Convert CGPoint to JSON string for UserDefaults storage
    func toJSONString() -> String? {
        guard let data = try? JSONEncoder().encode(self),
              let jsonString = String(data: data, encoding: .utf8) else {
            return nil
        }
        return jsonString
    }

    /// Create CGPoint from JSON string stored in UserDefaults
    static func fromJSONString(_ jsonString: String?) -> CGPoint? {
        guard let jsonString = jsonString,
              let data = jsonString.data(using: .utf8),
              let point = try? JSONDecoder().decode(CGPoint.self, from: data) else {
            return nil
        }
        return point
    }
}

// MARK: - FAB Position Manager
/// Centralized manager for FAB position storage and constraints
class FABPositionManager {
    static let shared = FABPositionManager()

    private init() {}

    // MARK: - Default Positions
    /// Default position for AI Chat FAB (bottom-right, above tab bar)
    /// Calculated dynamically based on screen size
    static var defaultAIFABPosition: CGPoint {
        let screenWidth = UIScreen.main.bounds.width
        let screenHeight = UIScreen.main.bounds.height
        let buttonWidth: CGFloat = 120
        let buttonHeight: CGFloat = 44
        let padding: CGFloat = 20
        let tabBarHeight: CGFloat = 100 // Approximate tab bar height
        let extraOffset: CGFloat = 60 // Move up a bit more from tab bar
        
        return CGPoint(
            x: screenWidth - padding - buttonWidth/2,
            y: screenHeight - tabBarHeight - padding - buttonHeight/2 - extraOffset
        )
    }

    /// Default position for Home FAB Container (bottom-right area, above AI FAB)
    static let defaultHomeFABPosition = CGPoint(x: 320, y: 500)

    // MARK: - Position Storage
    func saveAIFABPosition(_ position: CGPoint) {
        UserDefaults.standard.set(position.toJSONString(), forKey: "aiFabPosition")
    }

    func loadAIFABPosition() -> CGPoint {
        let jsonString = UserDefaults.standard.string(forKey: "aiFabPosition")
        if let savedPosition = CGPoint.fromJSONString(jsonString) {
            // Check if saved position is the old hardcoded default (might be off-screen)
            let oldDefault = CGPoint(x: 300, y: 400)
            if savedPosition == oldDefault {
                // Return new calculated default instead
                return Self.defaultAIFABPosition
            }
            return savedPosition
        }
        // No saved position - return calculated default (bottom-right, above tab bar)
        return Self.defaultAIFABPosition
    }

    func saveHomeFABPosition(_ position: CGPoint) {
        UserDefaults.standard.set(position.toJSONString(), forKey: "homeFabPosition")
    }

    func loadHomeFABPosition() -> CGPoint {
        let jsonString = UserDefaults.standard.string(forKey: "homeFabPosition")
        return CGPoint.fromJSONString(jsonString) ?? Self.defaultHomeFABPosition
    }

    // MARK: - Position Constraints
    /// Ensure FAB position stays within reasonable bounds
    func constrainPosition(_ position: CGPoint, fabSize: CGSize) -> CGPoint {
        let padding: CGFloat = 20
        // Use reasonable screen bounds for common devices
        let screenWidth: CGFloat = 400
        let screenHeight: CGFloat = 800
        let maxX = screenWidth - fabSize.width - padding
        let maxY = screenHeight - fabSize.height - padding - 100 // Above tab bar

        return CGPoint(
            x: max(padding, min(position.x, maxX)),
            y: max(padding + 50, min(position.y, maxY)) // Below status bar
        )
    }

    /// Reset positions to defaults
    func resetPositions() {
        UserDefaults.standard.removeObject(forKey: "aiFabPosition")
        UserDefaults.standard.removeObject(forKey: "homeFabPosition")
    }
}