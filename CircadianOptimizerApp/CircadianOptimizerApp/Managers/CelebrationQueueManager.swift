import Foundation
import SwiftUI
import Combine

// MARK: - Celebration Item Protocol
/// Unified protocol for all celebration types
protocol CelebrationItem {
    var id: String { get }
    var timestamp: Date { get }
}

// MARK: - Achievement Celebration Item
struct AchievementCelebrationItem: CelebrationItem {
    let id: String
    let timestamp: Date
    let achievement: any Achievement
}

// MARK: - Level Up Celebration Item
struct LevelUpCelebrationItem: CelebrationItem {
    let id: String
    let timestamp: Date
    let oldLevel: Int
    let newLevel: Int
}

// MARK: - Celebration Queue Manager
/// Manages a queue of celebrations to display sequentially
/// Prevents lost achievements when multiple unlock simultaneously
class CelebrationQueueManager: ObservableObject {
    static let shared = CelebrationQueueManager()
    
    // MARK: - Published Properties
    @Published var currentCelebration: CelebrationItem?
    @Published var isShowing: Bool = false
    @Published var queueCount: Int = 0
    
    // MARK: - Private Properties
    private var queue: [CelebrationItem] = []
    private var autoDismissTimer: Timer?
    
    private init() {
        // Private initializer for singleton
    }
    
    // MARK: - Queue Management
    
    /// Add a celebration to the queue
    func enqueue(_ item: CelebrationItem) {
        // Prevent duplicate celebrations
        if queue.contains(where: { $0.id == item.id }) {
            AppLogger.debug("Celebration already in queue: \(item.id)", category: .general)
            return
        }
        
        // Check queue size limit
        if queue.count >= CelebrationConstants.maxQueueSize {
            AppLogger.warning("Celebration queue full, dropping oldest item", category: .general)
            queue.removeFirst()
        }
        
        queue.append(item)
        queueCount = queue.count
        
        AppLogger.debug("Enqueued celebration: \(item.id), queue size: \(queue.count)", category: .general)
        
        // If not currently showing, show the next one
        if !isShowing {
            showNext()
        }
    }
    
    /// Show the next celebration in the queue
    func showNext() {
        guard !isShowing else {
            AppLogger.debug("Already showing celebration, waiting...", category: .general)
            return
        }
        
        guard let nextItem = queue.first else {
            AppLogger.debug("Queue empty, no celebrations to show", category: .general)
            return
        }
        
        // Remove from queue
        queue.removeFirst()
        queueCount = queue.count
        
        // Set current celebration
        currentCelebration = nextItem
        isShowing = true
        
        AppLogger.success("Showing celebration: \(nextItem.id)", category: .general)
        
        // Auto-dismiss after standardized delay
        autoDismissTimer?.invalidate()
        autoDismissTimer = Timer.scheduledTimer(withTimeInterval: CelebrationConstants.autoDismissDelay, repeats: false) { [weak self] _ in
            self?.dismiss()
        }
    }
    
    /// Dismiss current celebration and show next
    func dismiss() {
        guard isShowing else { return }
        
        autoDismissTimer?.invalidate()
        autoDismissTimer = nil
        
        isShowing = false
        currentCelebration = nil
        
        AppLogger.debug("Dismissed celebration", category: .general)
        
        // Small delay before showing next
        DispatchQueue.main.asyncAfter(deadline: .now() + CelebrationConstants.queueItemDelay) {
            self.showNext()
        }
    }
    
    /// Skip current celebration and show next immediately
    func skip() {
        dismiss()
    }
    
    /// Clear all celebrations in queue
    func clear() {
        queue.removeAll()
        queueCount = 0
        autoDismissTimer?.invalidate()
        autoDismissTimer = nil
        
        if isShowing {
            isShowing = false
            currentCelebration = nil
        }
        
        AppLogger.info("Cleared celebration queue", category: .general)
    }
    
    /// Get queue status
    var hasItems: Bool {
        !queue.isEmpty || isShowing
    }
    
    var remainingCount: Int {
        queue.count + (isShowing ? 1 : 0)
    }
}















