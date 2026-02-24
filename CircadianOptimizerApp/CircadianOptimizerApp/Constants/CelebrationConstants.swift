import Foundation

// MARK: - Celebration Constants
/// Standardized constants for celebration system
/// Ensures consistent timing and behavior across all celebration cards
struct CelebrationConstants {
    // MARK: - Timing Constants
    /// Standard auto-dismiss duration for all celebrations (6.5 seconds)
    static let autoDismissDelay: TimeInterval = 6.5
    
    /// Animation delays for celebration sequence
    static let confettiAnimationDelay: TimeInterval = 0.1
    static let badgeAnimationDelay: TimeInterval = 0.3
    static let buttonAnimationDelay: TimeInterval = 0.6
    
    /// Fade animation duration
    static let fadeAnimationDuration: TimeInterval = 0.3
    
    // MARK: - Queue Constants
    /// Maximum number of celebrations in queue
    static let maxQueueSize: Int = 10
    
    /// Delay between celebrations in queue
    static let queueItemDelay: TimeInterval = 0.5
}
















