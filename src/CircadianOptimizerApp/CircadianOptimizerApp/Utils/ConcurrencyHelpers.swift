import Foundation

// MARK: - Concurrency Type Aliases

/// Typealias to avoid conflict with custom Task struct in ProjectTaskManager
/// Use this when you need Swift's concurrency Task type
typealias ConcurrencyTask = _Concurrency.Task
