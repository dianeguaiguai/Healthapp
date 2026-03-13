import SwiftUI

// MARK: - Simplified Meal Input Sheet
/// Size-first meal logging with simplified quality selection
struct SimplifiedMealInputSheet: View {
    @Environment(\.dismiss) private var dismiss
    
    let onMealLogged: () -> Void
    let preselectedSize: MealSize?

    @State private var selectedSize: MealSize
    @State private var selectedMacroFocus: MacroFocus = .balanced
    @State private var isProcessed: Bool = false
    @State private var isLogging = false
    @State private var showMovementStatus = false
    @State private var loggedMealId: UUID?
    @State private var movementCheckTimer: Timer?

    @ObservedObject private var mealTrackingManager = MealTrackingManager.shared

    init(
        onMealLogged: @escaping () -> Void,
        preselectedSize: MealSize? = nil
    ) {
        self.onMealLogged = onMealLogged
        self.preselectedSize = preselectedSize
        _selectedSize = State(initialValue: preselectedSize ?? .medium)
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection
                    
                    // Size Selection (Primary)
                    sizeSelectionSection

                    // Macro Focus + Source Selection
                    macroFocusSection
                    
                    // Log Button
                    logButtonSection
                    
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
            Text("Log Your Meal")
                .font(.title2)
                .fontWeight(.bold)

            Text("Select size, focus, and source to track energy impact")
                .font(.subheadline)
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 16)
    }
    
    // MARK: - Size Selection Section
    
    private var sizeSelectionSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("How much did you eat?")
                .font(.headline)
                .foregroundColor(.primary)
            
            HStack(spacing: 12) {
                ForEach(MealSize.allCases, id: \.rawValue) { size in
                    sizeButton(size)
                }
            }
        }
        .padding(.horizontal, 16)
    }
    
    private func sizeButton(_ size: MealSize) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selectedSize = size
            }
            HapticManager.shared.impact(style: .light)
        }) {
            VStack(spacing: 8) {
                Text(sizeIcons(size))
                    .font(.system(size: 32))
                
                Text(size.rawValue)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 100)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selectedSize == size ? Color.orange.opacity(0.2) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selectedSize == size ? Color.orange : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
    
    private func sizeIcons(_ size: MealSize) -> String {
        switch size {
        case .small: return "🍽️"
        case .medium: return "🍽️🍽️"
        case .large: return "🍽️🍽️🍽️"
        }
    }
    
    // MARK: - Macro Focus + Source Section

    private var macroFocusSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Macro Focus row
            VStack(alignment: .leading, spacing: 12) {
                Text("What was the focus?")
                    .font(.headline)
                    .foregroundColor(.primary)

                HStack(spacing: 12) {
                    ForEach(MacroFocus.allCases, id: \.rawValue) { focus in
                        macroFocusButton(focus)
                    }
                }
            }

            // Source toggle
            VStack(alignment: .leading, spacing: 10) {
                Text("Food source")
                    .font(.headline)
                    .foregroundColor(.primary)

                HStack(spacing: 12) {
                    sourceButton(label: "Whole Foods", emoji: "🥦", selected: !isProcessed) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { isProcessed = false }
                        HapticManager.shared.impact(style: .light)
                    }
                    sourceButton(label: "Packaged / Fast Food", emoji: "🏭", selected: isProcessed) {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { isProcessed = true }
                        HapticManager.shared.impact(style: .light)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
    }

    private func macroFocusButton(_ focus: MacroFocus) -> some View {
        Button(action: {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                selectedMacroFocus = focus
            }
            HapticManager.shared.impact(style: .light)
        }) {
            VStack(spacing: 8) {
                Text(focus.emoji)
                    .font(.system(size: 32))

                Text(focus.shortName)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 100)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selectedMacroFocus == focus ? Color.orange.opacity(0.2) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selectedMacroFocus == focus ? Color.orange : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }

    private func sourceButton(label: String, emoji: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(emoji).font(.title3)
                Text(label)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(selected ? Color.green.opacity(0.2) : Color.gray.opacity(0.1))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(selected ? Color.green : Color.clear, lineWidth: 2)
            )
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Log Button Section
    
    private var logButtonSection: some View {
        Button(action: {
            logMeal()
        }) {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                Text("Log Meal")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(isLogging ? Color.gray.opacity(0.3) : Color.orange)
            )
            .foregroundColor(.white)
        }
        .disabled(isLogging)
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
    }
    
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
    
    // MARK: - Post-Meal Movement Status (Reuse from original)
    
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
                        
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: .orange))
                            .scaleEffect(0.8)
                            .padding(.top, 4)
                    }
                    .padding(12)
                    .background(Color.orange.opacity(0.15))
                    .cornerRadius(10)
                } else {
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
    
    /// Derive a legacy 1-5 quality score from the new 3-input model for backward-compat display code
    private func derivedMealQuality() -> Int {
        switch (selectedMacroFocus, isProcessed) {
        case (.protein, false):  return 5  // Whole Foods protein → best
        case (.balanced, false): return 4
        case (.carb, false):     return 3
        case (.protein, true):   return 3  // Packaged/Fast Food
        case (.balanced, true):  return 2
        case (.carb, true):      return 1  // Packaged/Fast Food carb → worst
        }
    }

    private func logMeal() {
        guard !isLogging else { return }
        isLogging = true

        AppLogger.info("[MEAL_UI] 🍽️ User tapped 'Log Meal' button", category: .energy)
        AppLogger.info("🍽️ [ENERGY_CACHE] [FAB] Logging meal via simplified input → Will trigger energy score update", category: .energy)
        AppLogger.info("[MEAL_UI] 📝 Selected: size=\(selectedSize.rawValue), focus=\(selectedMacroFocus.shortName), processed=\(isProcessed)", category: .energy)

        Task {
            do {
                AppLogger.info("[MEAL_UI] ⏳ Calling mealTrackingManager.recordMeal...", category: .energy)
                try await mealTrackingManager.recordMeal(
                    quality: derivedMealQuality(),
                    size: selectedSize,
                    method: .emojiPicker,
                    macroFocus: selectedMacroFocus,
                    isProcessed: isProcessed
                )
                AppLogger.info("[MEAL_UI] ✅ recordMeal completed successfully", category: .energy)
                
                await MainActor.run {
                    AppLogger.info("[MEAL_UI] 📊 Checking todaysMeals array (count: \(mealTrackingManager.todaysMeals.count))", category: .energy)
                    if let latestMeal = mealTrackingManager.todaysMeals.first {
                        AppLogger.info("[MEAL_UI] ✅ Found latest meal: ID=\(latestMeal.id), time=\(DateFormatterCache.shortTime.string(from: latestMeal.timestamp))", category: .energy)
                        loggedMealId = latestMeal.id
                        showMovementStatus = true
                        
                        Task {
                            await mealTrackingManager.detectPostMealMovement(for: latestMeal.id)
                        }
                    } else {
                        AppLogger.warning("[MEAL_UI] ⚠️ No meals found in todaysMeals array!", category: .energy)
                    }
                    isLogging = false
                }
            } catch {
                await MainActor.run {
                    isLogging = false
                    AppLogger.error("[MEAL_UI] ❌ Failed to log meal: \(error)", category: .energy)
                }
            }
        }
    }
}


