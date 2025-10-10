import Foundation
import SwiftUI
import Combine

// MARK: - Loading State Manager

/// Centralized loading state management for async operations
@MainActor
class LoadingStateManager: ObservableObject {
    static let shared = LoadingStateManager()
    
    @Published var isLoading = false
    @Published var loadingMessage = "Loading..."
    @Published var loadingProgress: Double? = nil
    @Published var currentOperation: LoadingOperation? = nil
    
    private var loadingOperations: Set<LoadingOperation> = []
    private var cancellables = Set<AnyCancellable>()
    
    private init() {}
    
    // MARK: - Public Interface
    
    /// Start a loading operation
    func startLoading(
        operation: LoadingOperation,
        message: String? = nil,
        progress: Double? = nil
    ) {
        loadingOperations.insert(operation)
        updateLoadingState()
        
        if let message = message {
            loadingMessage = message
        } else {
            loadingMessage = operation.defaultMessage
        }
        
        loadingProgress = progress
        currentOperation = operation
        
        AppLogger.debug("Started loading operation: \(operation.rawValue)", category: .general)
    }
    
    /// Update progress for current operation
    func updateProgress(_ progress: Double) {
        loadingProgress = progress
    }
    
    /// Complete a loading operation
    func completeLoading(operation: LoadingOperation) {
        loadingOperations.remove(operation)
        updateLoadingState()
        
        if loadingOperations.isEmpty {
            currentOperation = nil
            loadingProgress = nil
        }
        
        AppLogger.debug("Completed loading operation: \(operation.rawValue)", category: .general)
    }
    
    /// Cancel all loading operations
    func cancelAllLoading() {
        loadingOperations.removeAll()
        updateLoadingState()
        currentOperation = nil
        loadingProgress = nil
        
        AppLogger.debug("Cancelled all loading operations", category: .general)
    }
    
    /// Check if a specific operation is loading
    func isLoading(operation: LoadingOperation) -> Bool {
        return loadingOperations.contains(operation)
    }
    
    // MARK: - Private Methods
    
    private func updateLoadingState() {
        isLoading = !loadingOperations.isEmpty
    }
}

// MARK: - Loading Operations

enum LoadingOperation: String, CaseIterable, Hashable {
    case focusBlockCreation = "focus_block_creation"
    case focusBlockUpdate = "focus_block_update"
    case focusBlockDeletion = "focus_block_deletion"
    case energyCalculation = "energy_calculation"
    case goalProgressUpdate = "goal_progress_update"
    case calendarSync = "calendar_sync"
    case healthDataSync = "health_data_sync"
    case dataExport = "data_export"
    case smartSuggestions = "smart_suggestions"
    case conflictResolution = "conflict_resolution"
    
    var defaultMessage: String {
        switch self {
        case .focusBlockCreation:
            return "Creating focus block..."
        case .focusBlockUpdate:
            return "Updating focus block..."
        case .focusBlockDeletion:
            return "Deleting focus block..."
        case .energyCalculation:
            return "Calculating energy patterns..."
        case .goalProgressUpdate:
            return "Updating goal progress..."
        case .calendarSync:
            return "Syncing with calendar..."
        case .healthDataSync:
            return "Syncing health data..."
        case .dataExport:
            return "Exporting data..."
        case .smartSuggestions:
            return "Generating smart suggestions..."
        case .conflictResolution:
            return "Resolving conflicts..."
        }
    }
    
    var estimatedDuration: TimeInterval {
        switch self {
        case .focusBlockCreation, .focusBlockUpdate, .focusBlockDeletion:
            return 1.0
        case .energyCalculation:
            return 2.0
        case .goalProgressUpdate:
            return 1.5
        case .calendarSync:
            return 3.0
        case .healthDataSync:
            return 5.0
        case .dataExport:
            return 10.0
        case .smartSuggestions:
            return 2.5
        case .conflictResolution:
            return 1.0
        }
    }
}

// MARK: - Loading State View Modifier

struct LoadingStateModifier: ViewModifier {
    @StateObject private var loadingManager = LoadingStateManager.shared
    let operation: LoadingOperation
    let customMessage: String?
    let showProgress: Bool
    
    init(
        operation: LoadingOperation,
        customMessage: String? = nil,
        showProgress: Bool = false
    ) {
        self.operation = operation
        self.customMessage = customMessage
        self.showProgress = showProgress
    }
    
    func body(content: Content) -> some View {
        ZStack {
            content
                .disabled(loadingManager.isLoading(operation: operation))
                .opacity(loadingManager.isLoading(operation: operation) ? 0.6 : 1.0)
            
            if loadingManager.isLoading(operation: operation) {
                LoadingStateView(
                    message: customMessage ?? operation.defaultMessage,
                    showProgress: showProgress,
                    progress: showProgress ? loadingManager.loadingProgress : nil
                )
                .background(Color.black.opacity(0.1))
                .cornerRadius(12)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: loadingManager.isLoading(operation: operation))
    }
}

// MARK: - View Extensions

extension View {
    /// Add loading state to a view for a specific operation
    func loadingState(
        for operation: LoadingOperation,
        customMessage: String? = nil,
        showProgress: Bool = false
    ) -> some View {
        self.modifier(LoadingStateModifier(
            operation: operation,
            customMessage: customMessage,
            showProgress: showProgress
        ))
    }
}

// MARK: - Async Operation Helpers

extension LoadingStateManager {
    
    /// Execute an async operation with loading state
    func executeWithLoading<T>(
        operation: LoadingOperation,
        message: String? = nil,
        showProgress: Bool = false,
        task: @escaping () async throws -> T
    ) async throws -> T {
        
        startLoading(operation: operation, message: message)
        
        do {
            let result = try await task()
            completeLoading(operation: operation)
            return result
        } catch {
            completeLoading(operation: operation)
            throw error
        }
    }
    
    /// Execute an async operation with progress updates
    func executeWithProgress<T>(
        operation: LoadingOperation,
        message: String? = nil,
        task: @escaping (@escaping (Double) -> Void) async throws -> T
    ) async throws -> T {
        
        startLoading(operation: operation, message: message, progress: 0.0)
        
        do {
            let result = try await task { progress in
                Task { @MainActor in
                    self.updateProgress(progress)
                }
            }
            completeLoading(operation: operation)
            return result
        } catch {
            completeLoading(operation: operation)
            throw error
        }
    }
}
