//
//  SharedFocusBlockDetector.swift
//  CircadianOptimizerShortcuts
//
//  Created by AI Assistant for CircadianOptimizer
//  Detects focus block status from Shortcuts Extension using shared data
//

import Foundation

/// Detects focus block status from the Shortcuts Extension
/// Uses shared UserDefaults to communicate with the main app
struct SharedFocusBlockDetector {

    // Shared UserDefaults key for focus block status
    private static let focusBlockActiveKey = "com.circadianoptimizer.focusblock.active"
    private static let lastFocusUpdateKey = "com.circadianoptimizer.focusblock.lastupdate"

    /// App Group identifier for sharing data between main app and extension
    /// TODO: Replace with your actual App Group identifier
    private static let appGroupIdentifier = "group.com.CircadianOptimizerApp.shared"

    /// Checks if there's currently an active focus block
    /// Returns true if a focus block is active, false otherwise
    static func isActiveFocusBlock() -> Bool {
        print("🔍 [EXTENSION_DEBUG] Using file-based focus block detection")

        if let fileStatus = readFocusBlockStatusFromFile() {
            print("🔍 [EXTENSION_DEBUG] File read successful - isActive: \(fileStatus.isActive), lastUpdate: \(fileStatus.lastUpdate)")
            return fileStatus.isActive
        } else {
            print("🔍 [EXTENSION_DEBUG] No focus block file found or data is stale")
            return false
        }
    }

    /// Checks focus block status using the provided UserDefaults
    private static func checkFocusBlockStatus(using userDefaults: UserDefaults) -> Bool {
        // Get the focus block active status
        let isActive = userDefaults.bool(forKey: focusBlockActiveKey)

        // Get the last update timestamp to ensure data is fresh
        let lastUpdate = userDefaults.object(forKey: lastFocusUpdateKey) as? Date ?? Date.distantPast

        // Consider data stale if it's older than 5 minutes
        let maxAge: TimeInterval = 300 // 5 minutes
        let isDataFresh = Date().timeIntervalSince(lastUpdate) < maxAge

        // Debug logging
        let timeSinceUpdate = Date().timeIntervalSince(lastUpdate)
        print("🔍 [FOCUS_BLOCK_DEBUG] isActive: \(isActive), lastUpdate: \(lastUpdate), timeSinceUpdate: \(timeSinceUpdate)s, isDataFresh: \(isDataFresh)")

        // Only return active status if data is fresh
        let result = isActive && isDataFresh
        print("🔍 [FOCUS_BLOCK_DEBUG] Final result: \(result)")
        return result
    }

    /// Updates the focus block status (called from main app)
    /// This method should be called from the main app whenever focus block status changes
    static func updateFocusBlockStatus(isActive: Bool) {
        let timestamp = Date()
        print("🔄 [FOCUS_BLOCK_UPDATE] Setting focus block status to: \(isActive) at \(timestamp)")

        // Update App Group UserDefaults if available
        if let sharedDefaults = UserDefaults(suiteName: appGroupIdentifier) {
            sharedDefaults.set(isActive, forKey: focusBlockActiveKey)
            sharedDefaults.set(timestamp, forKey: lastFocusUpdateKey)
            print("🔄 [FOCUS_BLOCK_UPDATE] Updated App Group UserDefaults")
        } else {
            print("⚠️ [FOCUS_BLOCK_UPDATE] App Group UserDefaults not available")
        }

        // Also update standard UserDefaults as fallback
        UserDefaults.standard.set(isActive, forKey: focusBlockActiveKey)
        UserDefaults.standard.set(timestamp, forKey: lastFocusUpdateKey)
        print("🔄 [FOCUS_BLOCK_UPDATE] Updated standard UserDefaults")
    }

    /// Read focus block status from shared file
    private static func readFocusBlockStatusFromFile() -> FocusBlockStatusFile? {
        // Try App Group container first
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            let fileURL = containerURL.appendingPathComponent("focus_block_status.json")
            print("🔍 [EXTENSION_FILE] Checking App Group container: \(fileURL)")
            if let status = readFocusStatusFromURL(fileURL) {
                return status
            }
        } else {
            print("🔍 [EXTENSION_FILE] App Group container not available")
        }

        // Fallback to documents directory
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fileURL = documentsURL.appendingPathComponent("focus_block_status.json")
        print("🔍 [EXTENSION_FILE] Checking documents directory: \(fileURL)")
        return readFocusStatusFromURL(fileURL)
    }

    /// Helper to read focus status from specific URL
    private static func readFocusStatusFromURL(_ url: URL) -> FocusBlockStatusFile? {
        do {
            let data = try Data(contentsOf: url)
            let status = try JSONDecoder().decode(FocusBlockStatusFile.self, from: data)

            // Check if data is fresh (within 5 minutes)
            let maxAge: TimeInterval = 300 // 5 minutes
            let isDataFresh = Date().timeIntervalSince(status.lastUpdate) < maxAge

            if isDataFresh {
                print("🔍 [EXTENSION_FILE] Focus status read successfully: \(status.isActive)")
                return status
            } else {
                print("🔍 [EXTENSION_FILE] Focus status data is stale")
                return nil
            }
        } catch {
            print("🔍 [EXTENSION_FILE] Failed to read focus status: \(error)")
            return nil
        }
    }

    /// Gets detailed focus block information if available
    static func getFocusBlockInfo() -> FocusBlockInfo? {
        guard let fileStatus = readFocusBlockStatusFromFile(), fileStatus.isActive else { return nil }

        return FocusBlockInfo(
            isActive: fileStatus.isActive,
            blockType: fileStatus.blockType,
            endTime: fileStatus.endTime
        )
    }
}

/// File-based focus block status for JSON encoding
struct FocusBlockStatusFile: Codable {
    let isActive: Bool
    let lastUpdate: Date
    let blockType: String
    let endTime: Date?
}

/// Information about the current focus block
struct FocusBlockInfo {
    let isActive: Bool
    let blockType: String
    let endTime: Date?

    var remainingTime: TimeInterval? {
        guard let endTime = endTime else { return nil }
        return endTime.timeIntervalSinceNow
    }
}