//
//  ProjectTaskStorage.swift
//  CircadianOptimizerApp
//
//  Simple storage for project and task names with usage tracking
//

import Foundation

class ProjectTaskStorage: ObservableObject {

    // MARK: - Storage Keys
    private let projectsKey = "recentProjects"
    private let tasksKey = "recentTasks"
    private let projectUsageKey = "projectUsage"
    private let taskUsageKey = "taskUsage"

    // MARK: - Constants
    private let maxRecentItems = 20

    // MARK: - Published Properties
    @Published var recentProjects: [String] = []
    @Published var recentTasks: [String] = []

    // MARK: - Initialization
    init() {
        loadData()
    }

    // MARK: - Public Methods

    /// Save a project name and update recent list
    func saveProject(_ name: String) {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove if already exists (to move to top)
        recentProjects.removeAll { $0 == trimmedName }

        // Add to beginning
        recentProjects.insert(trimmedName, at: 0)

        // Limit to max items
        if recentProjects.count > maxRecentItems {
            recentProjects = Array(recentProjects.prefix(maxRecentItems))
        }

        // Increment usage count
        incrementUsage(for: trimmedName, key: projectUsageKey)

        saveProjects()

        AppLogger.debug("💾 Saved project: \(trimmedName)", category: .general)
    }

    /// Save a task name and update recent list
    func saveTask(_ name: String) {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }

        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)

        // Remove if already exists (to move to top)
        recentTasks.removeAll { $0 == trimmedName }

        // Add to beginning
        recentTasks.insert(trimmedName, at: 0)

        // Limit to max items
        if recentTasks.count > maxRecentItems {
            recentTasks = Array(recentTasks.prefix(maxRecentItems))
        }

        // Increment usage count
        incrementUsage(for: trimmedName, key: taskUsageKey)

        saveTasks()

        AppLogger.debug("💾 Saved task: \(trimmedName)", category: .general)
    }

    /// Get recent projects sorted by usage and recency
    func getRecentProjects() -> [String] {
        return recentProjects
    }

    /// Get recent tasks sorted by usage and recency
    func getRecentTasks() -> [String] {
        return recentTasks
    }

    /// Get project suggestions based on input text
    func getProjectSuggestions(for input: String) -> [String] {
        if input.isEmpty {
            return Array(recentProjects.prefix(5)) // Show top 5 recent
        }

        let lowercaseInput = input.lowercased()
        return recentProjects.filter {
            $0.lowercased().contains(lowercaseInput)
        }.prefix(5).map { $0 }
    }

    /// Get task suggestions based on input text
    func getTaskSuggestions(for input: String) -> [String] {
        if input.isEmpty {
            return Array(recentTasks.prefix(5)) // Show top 5 recent
        }

        let lowercaseInput = input.lowercased()
        return recentTasks.filter {
            $0.lowercased().contains(lowercaseInput)
        }.prefix(5).map { $0 }
    }

    /// Get usage count for a project
    func getProjectUsage(_ name: String) -> Int {
        return getUsageCount(for: name, key: projectUsageKey)
    }

    /// Get usage count for a task
    func getTaskUsage(_ name: String) -> Int {
        return getUsageCount(for: name, key: taskUsageKey)
    }

    // MARK: - Private Methods

    private func loadData() {
        // Load projects
        if let projectData = UserDefaults.standard.data(forKey: projectsKey),
           let projects = try? JSONDecoder().decode([String].self, from: projectData) {
            recentProjects = projects
        }

        // Load tasks
        if let taskData = UserDefaults.standard.data(forKey: tasksKey),
           let tasks = try? JSONDecoder().decode([String].self, from: taskData) {
            recentTasks = tasks
        }

        AppLogger.debug("📂 Loaded \(recentProjects.count) projects, \(recentTasks.count) tasks", category: .general)
    }

    private func saveProjects() {
        do {
            let data = try JSONEncoder().encode(recentProjects)
            UserDefaults.standard.set(data, forKey: projectsKey)
        } catch {
            AppLogger.error("❌ Failed to save projects: \(error)", category: .general)
        }
    }

    private func saveTasks() {
        do {
            let data = try JSONEncoder().encode(recentTasks)
            UserDefaults.standard.set(data, forKey: tasksKey)
        } catch {
            AppLogger.error("❌ Failed to save tasks: \(error)", category: .general)
        }
    }

    private func incrementUsage(for name: String, key: String) {
        var usageCounts = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
        usageCounts[name] = (usageCounts[name] ?? 0) + 1
        UserDefaults.standard.set(usageCounts, forKey: key)
    }

    private func getUsageCount(for name: String, key: String) -> Int {
        let usageCounts = UserDefaults.standard.dictionary(forKey: key) as? [String: Int] ?? [:]
        return usageCounts[name] ?? 0
    }
}

// MARK: - Shared Instance
extension ProjectTaskStorage {
    static let shared = ProjectTaskStorage()
}