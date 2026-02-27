//
//  SharedFocusBlockDetector.swift
//  CircadianOptimizerApp
//
//  Created by AI Assistant for CircadianOptimizer
//  Shared utility for communicating focus block status between main app and Shortcuts Extension
//

import Foundation

/// Detects focus block status and manages communication between main app and Shortcuts Extension
/// Uses shared UserDefaults to communicate focus block status
struct SharedFocusBlockDetector {

    // Shared UserDefaults keys for focus block status
    private static let focusBlockActiveKey = "com.circadianoptimizer.focusblock.active"
    private static let lastFocusUpdateKey = "com.circadianoptimizer.focusblock.lastupdate"
    private static let focusBlockTypeKey = "com.circadianoptimizer.focusblock.type"
    private static let focusBlockEndTimeKey = "com.circadianoptimizer.focusblock.endtime"

    /// App Group identifier for sharing data between main app and extension
    /// TODO: Configure App Group in Xcode project settings
    private static let appGroupIdentifier = "group.com.CircadianOptimizerApp.shared"

    /// Checks if there's currently an active focus block
    /// Returns true if a focus block is active, false otherwise
    static func isActiveFocusBlock() -> Bool {
        print("🔍 [SHARED_DETECTOR] Starting isActiveFocusBlock check")

        // Use file-based communication for consistency with extension
        let fileStatus = readFocusBlockStatusFromFile()
        let isActive = fileStatus?.isActive ?? false

        print("🔍 [SHARED_DETECTOR] Focus block status result: \(isActive)")
        if let status = fileStatus {
            print("🔍 [SHARED_DETECTOR] Status details - isActive: \(status.isActive), lastUpdate: \(status.lastUpdate), blockType: \(status.blockType)")
        } else {
            print("🔍 [SHARED_DETECTOR] No focus status file found or data is stale")
        }

        return isActive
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

        // Only return active status if data is fresh
        return isActive && isDataFresh
    }

    /// Updates the focus block status (called from main app)
    /// This method should be called from the main app whenever focus block status changes
    static func updateFocusBlockStatus(isActive: Bool, blockType: String? = nil, endTime: Date? = nil) {
        let timestamp = Date()
        print("🔄 [SHARED_DETECTOR] updateFocusBlockStatus called")
        print("🔄 [SHARED_DETECTOR] Parameters - isActive: \(isActive), blockType: \(blockType ?? "nil"), endTime: \(endTime?.description ?? "nil")")
        print("🔄 [SHARED_DETECTOR] Setting focus block status to: \(isActive) at \(timestamp)")

        // Use file-based communication since UserDefaults is sandboxed
        writeFocusBlockStatusToFile(isActive: isActive, timestamp: timestamp, blockType: blockType, endTime: endTime)

        print("📡 [SHARED_DETECTOR] Updated shared focus block status: \(isActive ? "ACTIVE" : "INACTIVE")")
    }

    /// Write focus block status to a shared file
    private static func writeFocusBlockStatusToFile(isActive: Bool, timestamp: Date, blockType: String?, endTime: Date?) {
        let focusStatus = FocusBlockStatusFile(
            isActive: isActive,
            lastUpdate: timestamp,
            blockType: blockType ?? "unknown",
            endTime: endTime
        )

        // Try App Group container first
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            let fileURL = containerURL.appendingPathComponent("focus_block_status.json")
            print("🔄 [FILE_WRITE] Writing to App Group container: \(fileURL)")
            writeFocusStatusToURL(focusStatus, to: fileURL)
        } else {
            // Fallback to documents directory
            let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            let fileURL = documentsURL.appendingPathComponent("focus_block_status.json")
            print("🔄 [FILE_WRITE] App Group not available, writing to documents: \(fileURL)")
            writeFocusStatusToURL(focusStatus, to: fileURL)
        }
    }

    /// Helper to write focus status to specific URL
    private static func writeFocusStatusToURL(_ status: FocusBlockStatusFile, to url: URL) {
        do {
            let data = try JSONEncoder().encode(status)
            try data.write(to: url)
            print("🔄 [FILE_SUCCESS] Focus status written successfully")
        } catch {
            print("❌ [FILE_ERROR] Failed to write focus status: \(error)")
        }
    }

    /// Read focus block status from shared file
    private static func readFocusBlockStatusFromFile() -> FocusBlockStatusFile? {
        print("🔍 [SHARED_DETECTOR] Reading focus block status from file")

        // Try App Group container first
        if let containerURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupIdentifier) {
            let fileURL = containerURL.appendingPathComponent("focus_block_status.json")
            print("🔍 [SHARED_DETECTOR] Trying App Group container: \(fileURL)")
            if let status = readFocusStatusFromURL(fileURL) {
                print("🔍 [SHARED_DETECTOR] Successfully read from App Group container")
                return status
            }
            print("🔍 [SHARED_DETECTOR] App Group container read failed, trying fallback")
        } else {
            print("🔍 [SHARED_DETECTOR] App Group container not available")
        }

        // Fallback to documents directory
        let documentsURL = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let fileURL = documentsURL.appendingPathComponent("focus_block_status.json")
        print("🔍 [SHARED_DETECTOR] Trying documents directory: \(fileURL)")
        let result = readFocusStatusFromURL(fileURL)

        if result != nil {
            print("🔍 [SHARED_DETECTOR] Successfully read from documents directory")
        } else {
            print("🔍 [SHARED_DETECTOR] Failed to read from documents directory")
        }

        return result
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
                print("🔄 [FILE_READ] Focus status read successfully: \(status.isActive)")
                return status
            } else {
                print("🔄 [FILE_READ] Focus status data is stale")
                return nil
            }
        } catch {
            print("🔄 [FILE_READ] No focus status file found or failed to read: \(error)")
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