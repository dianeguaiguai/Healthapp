import SwiftUI

// MARK: - Meal Quality Input Sheet

/// Complete meal input sheet with emoji picker (free) and photo input (paid)
/// Integrates with MealTrackingManager for seamless meal logging
struct MealQualityInputSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    let onMealLogged: () -> Void
    
    @State private var selectedQuality: MealQualityLevel = .minimallyProcessed
    @State private var selectedSize: MealSize = .medium
    // @State private var showingPhotoInput = false // Removed AI photo functionality
    @State private var isLogging = false
    @State private var showMovementStatus = false
    @State private var loggedMealId: UUID?
    @State private var movementCheckTimer: Timer?
    
    @ObservedObject private var mealTrackingManager = MealTrackingManager.shared
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection
                    
                    // Input method selection removed - only emoji picker now
                    // inputMethodSection
                    
                    // Quality and Size Selection
                    MealQualityPickerView(
                        selectedQuality: $selectedQuality,
                        selectedSize: $selectedSize,
                        onSave: {
                            logMealWithEmoji()
                        },
                        onCancel: {
                            dismiss()
                        }
                    )
                    .padding(.horizontal, 16)
                    
                    // Success message (if meal was just logged)
                    if showMovementStatus, let mealId = loggedMealId {
                        mealLoggedSuccessMessage
                    }
                    
                    // Post-meal movement status (if meal was logged)
                    if showMovementStatus, let mealId = loggedMealId {
                        postMealMovementStatus(mealId: mealId)
                    }
                }
                .padding(.vertical, 20)
            }
            .navigationTitle("Log Meal")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear {
                AppLogger.info("🍽️ [FAB_DEBUG] MealQualityInputSheet appeared - user can now log meal", category: .energy)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        dismiss()
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        onMealLogged()
                        dismiss()
                    }
                    .disabled(!showMovementStatus)
                }
            }
            // Removed AI photo input sheet functionality
            /* .sheet(isPresented: $showingPhotoInput) {
                PhotoMealInputView(
                    onMealAnalyzed: { quality, size, photoURL in
                        showingPhotoInput = false
                        logMealWithPhoto(quality: quality, size: size, photoURL: photoURL)
                    },
                    onCancel: {
                        showingPhotoInput = false
                    }
                )
            } */
            .onAppear {
                startMovementCheckTimer()
            }
            .onDisappear {
                stopMovementCheckTimer()
            }
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: 8) {
            Text("How was your meal?")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("Rate the quality to track metabolic impact")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 16)
    }
    
    // MARK: - Input Method Section (Removed AI Photo functionality)
    /*
    private var inputMethodSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Input Method")
                .font(.headline)
                .padding(.horizontal, 16)

            HStack(spacing: 12) {
                // Free: Emoji Picker (default)
                Button(action: {
                    // Emoji picker is already shown
                }) {
                    HStack {
                        Image(systemName: "face.smiling")
                        Text("Quick Pick")
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.blue.opacity(0.1))
                    .foregroundColor(.blue)
                    .cornerRadius(10)
                }
                .buttonStyle(.plain)

                // Paid: Photo Analysis (REMOVED)
                Button(action: {
                    showingPhotoInput = true
                }) {
                    HStack {
                        Image(systemName: "camera.fill")
                        Text("AI Photo")
                            .fontWeight(.medium)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(Color.purple.opacity(0.1))
                    .foregroundColor(.purple)
                    .cornerRadius(10)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
        }
    }
    */
    
    // MARK: - Success Message
    
    private var mealLoggedSuccessMessage: some View {
        HStack {
            Image(systemName: "checkmark.circle.fill")
                .foregroundColor(.green)
            Text("Meal logged successfully!")
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundColor(.primary)
            Spacer()
        }
        .padding(12)
        .background(Color.green.opacity(0.1))
        .cornerRadius(10)
        .padding(.horizontal, 16)
    }
    
    // MARK: - Post-Meal Movement Status
    
    private func postMealMovementStatus(mealId: UUID) -> some View {
        let meal = mealTrackingManager.todaysMeals.first(where: { $0.id == mealId })
        let hoursSinceMeal = meal.map { Date().timeIntervalSince($0.timestamp) / 3600.0 } ?? 0.0
        
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "figure.walk")
                    .foregroundColor(.green)
                Text("Post-Meal Movement")
                    .font(.headline)
                Spacer()
                
                // Refresh button
                Button(action: {
                    Task {
                        await mealTrackingManager.detectPostMealMovement(for: mealId)
                    }
                }) {
                    Image(systemName: "arrow.clockwise")
                        .font(.caption)
                        .foregroundColor(.blue)
                }
            }
            
            if let meal = meal {
                if meal.postMealMovement {
                    // Movement detected
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundColor(.green)
                            Text("Movement Detected")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.green)
                        }
                        
                        HStack {
                            Image(systemName: "timer")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            Text("\(meal.movementMinutes) minutes of activity")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        
                        Text("Great! Movement helps clear glucose and stabilize energy.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.top, 4)
                    }
                    .padding(12)
                    .background(Color.green.opacity(0.15))
                    .cornerRadius(10)
                } else if hoursSinceMeal < 0.5 {
                    // Still in detection window (first 30 minutes)
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "clock")
                                .foregroundColor(.orange)
                            Text("Monitoring Movement")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.orange)
                        }
                        
                        Text("We're checking for movement within 30 minutes of your meal...")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        // Progress indicator
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .orange))
                            .scaleEffect(0.8)
                            .padding(.top, 4)
                    }
                    .padding(12)
                    .background(Color.orange.opacity(0.15))
                    .cornerRadius(10)
                } else {
                    // Detection window passed, no movement detected
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Image(systemName: "exclamationmark.circle")
                                .foregroundColor(.red)
                            Text("No Movement Detected")
                                .font(.subheadline)
                                .fontWeight(.semibold)
                                .foregroundColor(.red)
                        }
                        
                        Text("No significant movement detected in the 30-minute window after your meal.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                        
                        Text("💡 Tip: Light movement after meals (5-10 min walk) helps stabilize glucose.")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .italic()
                            .padding(.top, 4)
                    }
                    .padding(12)
                    .background(Color.red.opacity(0.1))
                    .cornerRadius(10)
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.green.opacity(0.3), lineWidth: 1)
        )
        .padding(.horizontal, 16)
    }
    
    // MARK: - Movement Check Timer
    
    private func startMovementCheckTimer() {
        // Check for movement updates every 30 seconds
        movementCheckTimer = Timer.scheduledTimer(withTimeInterval: 30.0, repeats: true) { _ in
            if let mealId = loggedMealId {
                Task {
                    await mealTrackingManager.detectPostMealMovement(for: mealId)
                }
            }
        }
    }
    
    private func stopMovementCheckTimer() {
        movementCheckTimer?.invalidate()
        movementCheckTimer = nil
    }
    
    // MARK: - Meal Logging
    
    private func logMealWithEmoji() {
        guard !isLogging else { return }
        isLogging = true
        
        AppLogger.info("[MEAL_UI] 🍽️ User tapped 'Log Meal' button", category: .energy)
        AppLogger.info("🍽️ [ENERGY_CACHE] [FAB] Logging meal via meal card → Will trigger energy score update", category: .energy)
        AppLogger.info("[MEAL_UI] 📝 Selected: quality=\(selectedQuality.rawValue), size=\(selectedSize.rawValue)", category: .energy)
        
        Task {
            do {
                AppLogger.info("[MEAL_UI] ⏳ Calling mealTrackingManager.recordMeal...", category: .energy)
                try await mealTrackingManager.recordMeal(
                    quality: selectedQuality.rawValue,
                    size: selectedSize,
                    method: .emojiPicker
                )
                AppLogger.info("[MEAL_UI] ✅ recordMeal completed successfully", category: .energy)
                
                // Get the most recent meal (the one we just logged)
                await MainActor.run {
                    AppLogger.info("[MEAL_UI] 📊 Checking todaysMeals array (count: \(mealTrackingManager.todaysMeals.count))", category: .energy)
                    if let latestMeal = mealTrackingManager.todaysMeals.first {
                        AppLogger.info("[MEAL_UI] ✅ Found latest meal: ID=\(latestMeal.id), time=\(DateFormatterCache.shortTime.string(from: latestMeal.timestamp))", category: .energy)
                        loggedMealId = latestMeal.id
                        showMovementStatus = true
                        
                        // Trigger initial movement detection
                        AppLogger.info("[MEAL_UI] 🚀 Triggering immediate movement detection...", category: .energy)
                        Task {
                            await mealTrackingManager.detectPostMealMovement(for: latestMeal.id)
                        }
                    } else {
                        AppLogger.warning("[MEAL_UI] ⚠️ No meals found in todaysMeals array!", category: .energy)
                    }
                    isLogging = false
                    // Don't call onMealLogged() yet - wait for user to tap "Done"
                    // This keeps the sheet open to show movement status
                }
            } catch {
                await MainActor.run {
                    isLogging = false
                    AppLogger.error("[MEAL_UI] ❌ Failed to log meal: \(error)", category: .energy)
                }
            }
        }
    }
    
    // MARK: - Removed AI Photo Meal Logging Function
    /*
    private func logMealWithPhoto(quality: Int, size: MealSize, photoURL: URL?) {
        guard !isLogging else { return }
        isLogging = true

        AppLogger.info("🍽️ [ENERGY_CACHE] [FAB] Logging meal with photo via meal card → Will trigger energy score update", category: .energy)

        Task {
            do {
                try await mealTrackingManager.recordMeal(
                    quality: quality,
                    size: size,
                    method: .aiPhotoAnalysis,
                    photoURL: photoURL
                )

                await MainActor.run {
                    if let latestMeal = mealTrackingManager.todaysMeals.first {
                        loggedMealId = latestMeal.id
                        showMovementStatus = true

                        // Trigger initial movement detection
                        Task {
                            await mealTrackingManager.detectPostMealMovement(for: latestMeal.id)
                        }
                    }
                    isLogging = false
                    // Don't call onMealLogged() yet - wait for user to tap "Done"
                    // This keeps the sheet open to show movement status
                }
            } catch {
                await MainActor.run {
                    isLogging = false
                    AppLogger.error("Failed to log meal with photo: \(error)", category: .energy)
                }
            }
        }
    }
    */
}

// MARK: - Preview

#Preview {
    MealQualityInputSheet(onMealLogged: {})
}

