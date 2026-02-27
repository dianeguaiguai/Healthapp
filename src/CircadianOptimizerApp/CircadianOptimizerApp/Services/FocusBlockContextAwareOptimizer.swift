import Foundation

// MARK: - Focus Block Context Aware Optimizer
/// Adjusts optimal windows for other FABs based on scheduled focus blocks
class FocusBlockContextAwareOptimizer {
    static let shared = FocusBlockContextAwareOptimizer()
    
    private init() {}
    
    /// Adjust optimal windows for a given FAB type considering scheduled focus blocks
    static func adjustWindows(
        _ baseWindows: [(start: Double, end: Double)],
        for type: ActionType,
        considering focusBlocks: [FocusBlock]
    ) -> [(start: Double, end: Double)] {
        guard !focusBlocks.isEmpty else { return baseWindows }
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        // Filter to today's focus blocks
        let todayBlocks = focusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: today)
        }
        
        guard !todayBlocks.isEmpty else { return baseWindows }
        
        var adjustedWindows = baseWindows
        
        switch type {
        case .water:
            // Add pre-focus hydration windows (30 min before focus block)
            for block in todayBlocks {
                let blockHour = calendar.component(.hour, from: block.startTime)
                let blockMinute = calendar.component(.minute, from: block.startTime)
                let blockDecimal = Double(blockHour) + Double(blockMinute) / 60.0
                
                // Pre-focus window: 30 min before to 10 min before
                let preWindowStart = (blockDecimal - 0.5 + 24).truncatingRemainder(dividingBy: 24)
                let preWindowEnd = (blockDecimal - 0.167 + 24).truncatingRemainder(dividingBy: 24)
                
                // Only add if it doesn't overlap with existing windows
                if !adjustedWindows.contains(where: { window in
                    windowsOverlap(window, (preWindowStart, preWindowEnd))
                }) {
                    adjustedWindows.append((preWindowStart, preWindowEnd))
                }
            }
            
        case .coffee:
            // Add pre-focus caffeine windows (45-90 min before focus block)
            for block in todayBlocks {
                let blockHour = calendar.component(.hour, from: block.startTime)
                let blockMinute = calendar.component(.minute, from: block.startTime)
                let blockDecimal = Double(blockHour) + Double(blockMinute) / 60.0
                
                // Pre-focus window: 90 min before to 45 min before
                let preWindowStart = (blockDecimal - 1.5 + 24).truncatingRemainder(dividingBy: 24)
                let preWindowEnd = (blockDecimal - 0.75 + 24).truncatingRemainder(dividingBy: 24)
                
                // Only add if it doesn't overlap with existing windows
                if !adjustedWindows.contains(where: { window in
                    windowsOverlap(window, (preWindowStart, preWindowEnd))
                }) {
                    adjustedWindows.append((preWindowStart, preWindowEnd))
                }
            }
            
        case .meals:
            // Remove/reduce meal windows 60-90 min before focus blocks
            var filteredWindows: [(start: Double, end: Double)] = []
            
            for window in adjustedWindows {
                var shouldKeep = true
                
                for block in todayBlocks {
                    let blockHour = calendar.component(.hour, from: block.startTime)
                    let blockMinute = calendar.component(.minute, from: block.startTime)
                    let blockDecimal = Double(blockHour) + Double(blockMinute) / 60.0
                    
                    // Check if window is 60-90 min before focus block
                    let windowEnd = window.end
                    let timeBeforeBlock = (blockDecimal - windowEnd + 24).truncatingRemainder(dividingBy: 24)
                    
                    if timeBeforeBlock >= 1.0 && timeBeforeBlock <= 1.5 {
                        // Reduce window size or remove
                        shouldKeep = false
                        break
                    }
                }
                
                if shouldKeep {
                    filteredWindows.append(window)
                }
            }
            
            adjustedWindows = filteredWindows
            
        case .recovery:
            // Add post-focus recovery windows (30-90 min after focus block ends)
            for block in todayBlocks {
                let blockEndTime = block.endTime
                let blockEndHour = calendar.component(.hour, from: blockEndTime)
                let blockEndMinute = calendar.component(.minute, from: blockEndTime)
                let blockEndDecimal = Double(blockEndHour) + Double(blockEndMinute) / 60.0
                
                // Post-focus window: 30 min after to 90 min after
                let postWindowStart = (blockEndDecimal + 0.5).truncatingRemainder(dividingBy: 24)
                let postWindowEnd = (blockEndDecimal + 1.5).truncatingRemainder(dividingBy: 24)
                
                // Only add if it doesn't overlap with existing windows
                if !adjustedWindows.contains(where: { window in
                    windowsOverlap(window, (postWindowStart, postWindowEnd))
                }) {
                    adjustedWindows.append((postWindowStart, postWindowEnd))
                }
            }
            
        case .exercise:
            // Remove exercise windows that conflict with focus blocks
            var filteredWindows: [(start: Double, end: Double)] = []
            
            for window in adjustedWindows {
                var conflicts = false
                
                for block in todayBlocks {
                    let blockStart = calendar.component(.hour, from: block.startTime)
                    let blockEnd = calendar.component(.hour, from: block.endTime)
                    let windowStart = Int(window.start)
                    let windowEnd = Int(window.end)
                    
                    // Check for overlap
                    if !(windowEnd <= blockStart || windowStart >= blockEnd) {
                        conflicts = true
                        break
                    }
                }
                
                if !conflicts {
                    filteredWindows.append(window)
                }
            }
            
            adjustedWindows = filteredWindows
            
        default:
            // No adjustments for other types
            break
        }
        
        return adjustedWindows
    }
    
    /// Check if two windows overlap
    private static func windowsOverlap(_ window1: (start: Double, end: Double), _ window2: (start: Double, end: Double)) -> Bool {
        // Handle windows that span midnight
        let w1Start = window1.start
        let w1End = window1.end > window1.start ? window1.end : window1.end + 24.0
        let w2Start = window2.start
        let w2End = window2.end > window2.start ? window2.end : window2.end + 24.0
        
        return !(w1End <= w2Start || w1Start >= w2End)
    }
    
    /// Get tooltip reason for a window considering focus blocks
    static func getTooltipReason(
        for window: (start: Double, end: Double),
        type: ActionType,
        scheduledFocusBlocks: [FocusBlock]
    ) -> String {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        
        let todayBlocks = scheduledFocusBlocks.filter { block in
            calendar.isDate(block.startTime, inSameDayAs: today)
        }
        
        let windowStart = Int(window.start)
        let windowEnd = Int(window.end)
        
        switch type {
        case .water:
            // Check for nearby focus blocks
            for block in todayBlocks {
                let blockHour = calendar.component(.hour, from: block.startTime)
                let timeDiff = abs(blockHour - windowStart)
                
                if timeDiff <= 1 {
                    let formatter = DateFormatter()
                    formatter.timeStyle = .short
                    return "Hydrate before focus block at \(formatter.string(from: block.startTime))"
                }
            }
            return "Optimal hydration window"
            
        case .coffee:
            // Check for nearby focus blocks
            for block in todayBlocks {
                let blockHour = calendar.component(.hour, from: block.startTime)
                let timeDiff = abs(blockHour - windowStart)
                
                if timeDiff <= 2 {
                    let formatter = DateFormatter()
                    formatter.timeStyle = .short
                    return "Coffee timing optimized for focus block at \(formatter.string(from: block.startTime))"
                }
            }
            return "Optimal caffeine window"
            
        case .meals:
            // Check if window was removed due to focus block
            for block in todayBlocks {
                let blockHour = calendar.component(.hour, from: block.startTime)
                let timeDiff = abs(blockHour - windowStart)
                
                if timeDiff <= 2 {
                    return "Avoid heavy meals before focus block"
                }
            }
            return "Optimal meal window"
            
        case .recovery:
            // Check for post-focus recovery
            for block in todayBlocks {
                let blockEndHour = calendar.component(.hour, from: block.endTime)
                let timeDiff = abs(blockEndHour - windowStart)
                
                if timeDiff <= 1 {
                    return "Recovery after focus block"
                }
            }
            return "Optimal recovery window"
            
        case .exercise:
            return "Optimal exercise window"
            
        default:
            return "Optimal window"
        }
    }
}

