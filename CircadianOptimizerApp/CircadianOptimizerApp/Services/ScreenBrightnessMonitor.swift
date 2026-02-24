import Foundation
import UIKit
import Combine

// MARK: - Screen Brightness Monitor
/// Monitors device screen brightness to infer light exposure

@MainActor
class ScreenBrightnessMonitor: ObservableObject {
    static let shared = ScreenBrightnessMonitor()
    
    @Published var currentBrightness: Double = 0.0
    @Published var brightnessHistory: [BrightnessRecord] = []
    
    private var monitoringTimer: Timer?
    private var lastBrightnessCheck: Date?
    private let samplingInterval: TimeInterval = 5 * 60 // 5 minutes
    private let sustainedDurationThreshold: TimeInterval = 10 * 60 // 10 minutes
    
    private init() {
        startMonitoring()
    }
    
    /// Start monitoring screen brightness
    func startMonitoring() {
        // Stop existing timer if any
        stopMonitoring()
        
        // Initial reading
        updateBrightness()
        
        // Schedule periodic checks
        monitoringTimer = Timer.scheduledTimer(withTimeInterval: samplingInterval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.updateBrightness()
            }
        }
    }
    
    /// Stop monitoring
    func stopMonitoring() {
        monitoringTimer?.invalidate()
        monitoringTimer = nil
    }
    
    /// Update current brightness reading
    private func updateBrightness() {
        let brightness = Double(UIScreen.main.brightness)
        currentBrightness = brightness
        
        let record = BrightnessRecord(
            timestamp: Date(),
            brightnessLevel: brightness,
            ambientLightLevel: nil // Not available on iOS without external sensor
        )
        
        brightnessHistory.append(record)
        lastBrightnessCheck = Date()
        
        AppLogger.debug("[BRIGHTNESS_MONITOR] 📱 Brightness updated: \(String(format: "%.2f", brightness)) (history count: \(brightnessHistory.count))", category: .health)
        
        // Keep only last 24 hours of history
        let cutoffDate = Date().addingTimeInterval(-24 * 3600)
        let beforeCount = brightnessHistory.count
        brightnessHistory.removeAll { $0.timestamp < cutoffDate }
        if brightnessHistory.count < beforeCount {
            AppLogger.debug("[BRIGHTNESS_MONITOR] 🧹 Cleaned up \(beforeCount - brightnessHistory.count) old brightness records", category: .health)
        }
    }
    
    /// Get brightness records for a time period
    func getBrightnessRecords(from startTime: Date, to endTime: Date) -> [BrightnessRecord] {
        return brightnessHistory.filter { record in
            record.timestamp >= startTime && record.timestamp <= endTime
        }
    }
    
    /// Analyze brightness pattern for light exposure inference
    func analyzeBrightnessPattern(from startTime: Date, to endTime: Date) -> BrightnessAnalysis? {
        let records = getBrightnessRecords(from: startTime, to: endTime)
        AppLogger.info("[BRIGHTNESS_MONITOR] 🔍 Analyzing brightness pattern from \(startTime) to \(endTime) (found \(records.count) records)", category: .health)
        guard !records.isEmpty else {
            AppLogger.info("[BRIGHTNESS_MONITOR] ⚠️ No brightness records found in time range", category: .health)
            return nil
        }
        
        let averageBrightness = records.map { $0.brightnessLevel }.reduce(0, +) / Double(records.count)
        let maxBrightness = records.map { $0.brightnessLevel }.max() ?? 0.0
        
        // Check for sustained high brightness
        var sustainedHighBrightnessDuration: TimeInterval = 0
        var currentSustainedStart: Date?
        
        for record in records.sorted(by: { $0.timestamp < $1.timestamp }) {
            if record.brightnessLevel > 0.7 {
                if currentSustainedStart == nil {
                    currentSustainedStart = record.timestamp
                }
            } else {
                if let start = currentSustainedStart {
                    let duration = record.timestamp.timeIntervalSince(start)
                    if duration >= sustainedDurationThreshold {
                        sustainedHighBrightnessDuration += duration
                    }
                    currentSustainedStart = nil
                }
            }
        }
        
        // Check final sustained period
        if let start = currentSustainedStart, let lastRecord = records.last {
            let duration = lastRecord.timestamp.timeIntervalSince(start)
            if duration >= sustainedDurationThreshold {
                sustainedHighBrightnessDuration += duration
            }
        }
        
        // Determine if auto-brightness is likely enabled (brightness changes frequently)
        let brightnessChanges = records.count > 1 ? records.enumerated().filter { index, _ in
            index > 0 && abs(records[index].brightnessLevel - records[index - 1].brightnessLevel) > 0.1
        }.count : 0
        let likelyAutoBrightness = brightnessChanges > records.count / 3
        
        let analysis = BrightnessAnalysis(
            averageBrightness: averageBrightness,
            maxBrightness: maxBrightness,
            sustainedHighBrightnessDuration: sustainedHighBrightnessDuration,
            likelyAutoBrightness: likelyAutoBrightness,
            recordCount: records.count
        )
        
        AppLogger.info("[BRIGHTNESS_MONITOR] ✅ Analysis complete: avg=\(String(format: "%.2f", averageBrightness)), max=\(String(format: "%.2f", maxBrightness)), sustained=\(Int(sustainedHighBrightnessDuration))s, autoBrightness=\(likelyAutoBrightness), confidence=\(analysis.confidence)", category: .health)
        
        return analysis
    }
    
    /// Check if current time is within daytime hours (for filtering)
    private func isDaytime(_ date: Date) -> Bool {
        let hour = Calendar.current.component(.hour, from: date)
        // Daytime: 6 AM - 8 PM
        return hour >= 6 && hour < 20
    }
}

// MARK: - Brightness Analysis

struct BrightnessAnalysis {
    let averageBrightness: Double
    let maxBrightness: Double
    let sustainedHighBrightnessDuration: TimeInterval
    let likelyAutoBrightness: Bool
    let recordCount: Int
    
    /// Determine confidence level for brightness-based light inference
    var confidence: BrightnessConfidence {
        if sustainedHighBrightnessDuration >= 10 * 60 && maxBrightness > 0.7 {
            return likelyAutoBrightness ? .medium : .high
        } else if sustainedHighBrightnessDuration >= 5 * 60 && maxBrightness > 0.5 {
            return .low
        } else {
            return .none
        }
    }
    
    /// Estimate light level from brightness
    var estimatedLightLevel: LightLevel? {
        guard confidence != .none else { return nil }
        
        if maxBrightness > 0.7 && sustainedHighBrightnessDuration >= 10 * 60 {
            return .bright
        } else if maxBrightness > 0.5 {
            return .moderate
        } else {
            return nil
        }
    }
}

enum BrightnessConfidence {
    case high
    case medium
    case low
    case none
}

enum LightLevel {
    case bright
    case moderate
    case dim
}

