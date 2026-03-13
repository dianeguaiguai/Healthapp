import SwiftUI

// MARK: - Energy Mode Enum
enum EnergyMode {
    case peak
    case low
    
    var color: Color {
        switch self {
        case .peak: return .green
        case .low: return .orange
        }
    }
    
    var emoji: String {
        switch self {
        case .peak: return "⚡"
        case .low: return "😴"
        }
    }
    
    var label: String {
        switch self {
        case .peak: return "Peak Energy"
        case .low: return "Low Energy"
        }
    }
}

// MARK: - Consolidated Energy Patterns Step View
/// Combines high and low energy patterns into a single, more intuitive step
/// Uses 2-2.5 hour time slots instead of individual hours
struct ConsolidatedEnergyPatternsStepView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    let onNext: () -> Void
    let onBack: () -> Void
    
    @State private var mode: EnergyMode = .peak
    @State private var selectedPeakSlots: Set<Int> = [] // Slot indices
    @State private var selectedLowSlots: Set<Int> = [] // Slot indices
    
    // Dynamic 2-2.5 hour time slots based on user's wake time
    // Filtered to exclude slots before sleep time
    private var timeSlots: [(index: Int, startHour: Int, duration: Double, hours: [Int], timeRange: String)] {
        let calendar = Calendar.current
        let wakeHour = calendar.component(.hour, from: onboardingManager.wakeTime)
        let sleepHour = calendar.component(.hour, from: onboardingManager.sleepTime)
        
        // Start at wake time (not before)
        let startHour = wakeHour
        
        // Create ~10 slots alternating between 2-hour and 2.5-hour durations
        // Pattern: 2, 2.5, 2, 2.5, 2, 2.5, 2, 2.5, 2, 2.5 = 22.5 hours
        // Last slot will be adjusted to cover remaining time
        var slots: [(index: Int, startHour: Int, duration: Double, hours: [Int], timeRange: String)] = []
        var currentStartHour = startHour
        var totalHours: Double = 0
        let targetTotalHours: Double = 24.0
        var slotIndex = 0
        
        for index in 0..<10 {
            // Alternate between 2 and 2.5 hours
            var duration: Double
            if index % 2 == 0 {
                duration = 2.0
            } else {
                duration = 2.5
            }
            
            // Adjust last slot to cover remaining time
            if totalHours + duration >= targetTotalHours {
                duration = targetTotalHours - totalHours
            }
            
            let slotStartHour = currentStartHour
            
            // Calculate end hour
            let endHourDecimal = Double(slotStartHour) + duration
            let endHour = Int(endHourDecimal) % 24
            let endMinute = Int((endHourDecimal.truncatingRemainder(dividingBy: 1.0)) * 60)
            
            // Skip slots that are during sleep time (between sleep time and wake time)
            // We want to show slots from wake time to sleep time
            let shouldSkip: Bool
            if sleepHour > wakeHour {
                // Normal case: sleep is later in the day than wake (e.g., wake 7 AM, sleep 11 PM)
                // Skip if slot starts before wake time (we start at wake time, so this shouldn't happen)
                // or if slot starts at or after sleep time
                shouldSkip = slotStartHour >= sleepHour || slotStartHour < wakeHour
            } else {
                // Sleep crosses midnight (e.g., wake 7 AM, sleep 1 AM)
                // Skip if slot is between sleep and wake (the sleep period)
                shouldSkip = slotStartHour >= sleepHour && slotStartHour < wakeHour
            }
            
            // Only include slots that are not during sleep time
            if !shouldSkip {
                // Calculate hours in this slot
                // For a 2-hour slot: includes 2 full hours (e.g., 6-8 includes 6, 7)
                // For a 2.5-hour slot: includes 2 full hours + the 30-minute period (e.g., 8-10:30 includes 8, 9, 10)
                var hoursInSlot: [Int] = []
                let maxHours = Int(duration.rounded(.up))
                
                // Add all full hours in the slot
                var hour = slotStartHour
                var addedCount = 0
                
                while addedCount < maxHours {
                    hoursInSlot.append(hour)
                    hour = (hour + 1) % 24
                    addedCount += 1
                    // Stop if we've wrapped around
                    if hour == slotStartHour {
                        break
                    }
                }
                
                // Format time range (AM only once)
                let timeRange = formatTimeRange(startHour: slotStartHour, duration: duration)
                
                slots.append((
                    index: slotIndex,
                    startHour: slotStartHour,
                    duration: duration,
                    hours: hoursInSlot,
                    timeRange: timeRange
                ))
                
                slotIndex += 1
            }
            
            // Move to next slot start
            let nextStartDecimal = Double(slotStartHour) + duration
            currentStartHour = Int(nextStartDecimal) % 24
            totalHours += duration
            
            // If we've covered 24 hours, stop
            if totalHours >= targetTotalHours {
                break
            }
        }
        
        return slots
    }
    
    private func formatTimeRange(startHour: Int, duration: Double) -> String {
        let calendar = Calendar.current
        let baseDate = calendar.startOfDay(for: Date())
        
        // Calculate end time (round to nearest hour for display)
        let endHourDecimal = Double(startHour) + duration
        let endHour = Int(endHourDecimal.rounded()) % 24
        
        // Format start time (always :00)
        let startDate = calendar.date(bySettingHour: startHour, minute: 0, second: 0, of: baseDate) ?? Date()
        // Format end time (always :00, rounded from actual duration)
        let endDate = calendar.date(bySettingHour: endHour, minute: 0, second: 0, of: baseDate) ?? Date()
        
        // Use 12-hour format with :00 for minutes
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "h:00"
        
        let startTimeString = timeFormatter.string(from: startDate)
        let endTimeString = timeFormatter.string(from: endDate)
        
        // Determine AM/PM for the end time (use that for both)
        let amPmFormatter = DateFormatter()
        amPmFormatter.dateFormat = "a"
        let amPm = amPmFormatter.string(from: endDate)
        
        return "\(startTimeString) - \(endTimeString) \(amPm)"
    }
    
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
    
    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                // Header
                HStack {
                    Button(action: onBack) {
                        Circle()
                            .fill(Color.white)
                            .frame(width: 40, height: 40)
                            .shadow(radius: 4)
                            .overlay(
                                Image(systemName: "chevron.left")
                                    .foregroundColor(.primary)
                            )
                    }
                    Spacer()
                }
                .padding(.horizontal)
                
                // Progress badge
                Text("\(Int(onboardingManager.progress * 100))% Complete")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(Color.purple)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.purple.opacity(0.2))
                    .cornerRadius(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                
                // Title
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your energy pattern")
                        .font(.largeTitle)
                        .fontWeight(.bold)
                    Text("When do you feel most and least energized?")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal)
                
                // Mode toggle
                HStack(spacing: 8) {
                    ForEach([EnergyMode.peak, EnergyMode.low], id: \.self) { m in
                        Button(action: {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                mode = m
                            }
                            HapticManager.shared.impact(style: .light)
                        }) {
                            HStack(spacing: 4) {
                                Text(m.emoji)
                                Text(m.label)
                                    .fontWeight(.semibold)
                            }
                            .foregroundColor(mode == m ? .white : .primary)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .background(mode == m ? m.color : Color.clear)
                            .cornerRadius(12)
                            .shadow(radius: mode == m ? 8 : 0)
                        }
                    }
                }
                .padding(4)
                .background(Color.gray.opacity(0.2))
                .cornerRadius(16)
                .padding(.horizontal)
                
                // Instructions
                Text(mode == .peak ?
                     "Tap the time slots when you feel most alert and productive" :
                     "Tap the time slots when you typically feel low energy or sluggish")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.white)
                    .cornerRadius(16)
                    .shadow(radius: 4)
                    .animation(.easeInOut, value: mode)
                    .padding(.horizontal)
                
                // Time slot grid
                VStack(spacing: 12) {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(timeSlots, id: \.index) { slot in
                            TimeSlotButton(
                                timeRange: slot.timeRange,
                                isSelected: isSlotSelected(slot.index),
                                color: slotColor(slot.index),
                                isOtherModeSelected: {
                                    let isPeakSelected = selectedPeakSlots.contains(slot.index)
                                    let isLowSelected = selectedLowSlots.contains(slot.index)
                                    if mode == .peak {
                                        return isLowSelected
                                    } else {
                                        return isPeakSelected
                                    }
                                }()
                            ) {
                                toggleSlot(slot.index)
                            }
                        }
                    }
                }
                .padding()
                .background(Color.white)
                .cornerRadius(24)
                .shadow(color: .black.opacity(0.1), radius: 16, y: 8)
                .padding(.horizontal)
                
                // Preview
                if !selectedPeakSlots.isEmpty || !selectedLowSlots.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Your Pattern Preview")
                            .fontWeight(.semibold)
                        
                        VStack(alignment: .leading, spacing: 8) {
                            if !selectedPeakSlots.isEmpty {
                                HStack(spacing: 8) {
                                    Text("⚡ Peak:")
                                        .foregroundColor(.green)
                                        .fontWeight(.semibold)
                                    Text("\(selectedPeakSlots.count) slot\(selectedPeakSlots.count != 1 ? "s" : "") selected")
                                        .foregroundColor(.secondary)
                                }
                                .font(.subheadline)
                            }
                            
                            if !selectedLowSlots.isEmpty {
                                HStack(spacing: 8) {
                                    Text("😴 Low:")
                                        .foregroundColor(.orange)
                                        .fontWeight(.semibold)
                                    Text("\(selectedLowSlots.count) slot\(selectedLowSlots.count != 1 ? "s" : "") selected")
                                        .foregroundColor(.secondary)
                                }
                                .font(.subheadline)
                            }
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.purple.opacity(0.1))
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.purple.opacity(0.3), lineWidth: 2)
                    )
                    .cornerRadius(16)
                    .transition(.opacity.combined(with: .offset(y: 20)))
                    .padding(.horizontal)
                }
                
                // Continue button
                Button(action: {
                    saveData()
                    HapticManager.shared.notification(type: .success)
                    onNext()
                }) {
                    Text("Continue")
                        .fontWeight(.semibold)
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(
                            LinearGradient(
                                colors: [Color.purple, Color.blue],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .cornerRadius(16)
                        .shadow(radius: 8)
                }
                .disabled(!canContinue)
                .opacity(canContinue ? 1.0 : 0.5)
                .padding(.horizontal)
            }
            .padding(.vertical)
        }
        .background(
            LinearGradient(
                colors: [Color.blue.opacity(0.05), Color.purple.opacity(0.05), Color.pink.opacity(0.05)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .onAppear {
            loadExistingData()
        }
    }
    
    private var canContinue: Bool {
        !selectedPeakSlots.isEmpty || !selectedLowSlots.isEmpty
    }
    
    private func isSlotSelected(_ slotIndex: Int) -> Bool {
        // Show selection if it's selected in the current mode OR in the other mode
        // This way users can see both peak and low selections
        let isPeakSelected = selectedPeakSlots.contains(slotIndex)
        let isLowSelected = selectedLowSlots.contains(slotIndex)
        
        switch mode {
        case .peak:
            return isPeakSelected
        case .low:
            return isLowSelected
        }
    }
    
    // Helper to determine which color to show
    // Peak selections always stay green, even when in low energy mode
    private func slotColor(_ slotIndex: Int) -> Color {
        let isPeakSelected = selectedPeakSlots.contains(slotIndex)
        let isLowSelected = selectedLowSlots.contains(slotIndex)
        
        // If selected in both modes, use current mode color
        if isPeakSelected && isLowSelected {
            return mode.color
        }
        
        // If selected in current mode, use current mode color
        if mode == .peak && isPeakSelected {
            return EnergyMode.peak.color
        }
        if mode == .low && isLowSelected {
            return EnergyMode.low.color
        }
        
        // If selected in other mode:
        // - Peak selections always stay green (not muted) when in low energy mode
        // - Low selections show muted orange when in peak energy mode
        if isPeakSelected {
            // Keep peak selections green even when viewing low energy mode
            return EnergyMode.peak.color
        }
        if isLowSelected {
            return EnergyMode.low.color.opacity(0.5)
        }
        
        return Color.gray.opacity(0.1)
    }
    
    private func toggleSlot(_ slotIndex: Int) {
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            switch mode {
            case .peak:
                if selectedPeakSlots.contains(slotIndex) {
                    selectedPeakSlots.remove(slotIndex)
                } else {
                    selectedPeakSlots.insert(slotIndex)
                }
            case .low:
                if selectedLowSlots.contains(slotIndex) {
                    selectedLowSlots.remove(slotIndex)
                } else {
                    selectedLowSlots.insert(slotIndex)
                }
            }
        }
        
        HapticManager.shared.impact(style: .light)
    }
    
    private func saveData() {
        // Convert selected slots to hours
        var peakHours: [Int] = []
        var lowHours: [Int] = []
        
        for slot in timeSlots {
            if selectedPeakSlots.contains(slot.index) {
                peakHours.append(contentsOf: slot.hours)
            }
            if selectedLowSlots.contains(slot.index) {
                lowHours.append(contentsOf: slot.hours)
            }
        }
        
        // Remove duplicates and sort
        peakHours = Array(Set(peakHours)).sorted()
        lowHours = Array(Set(lowHours)).sorted()
        
        // Save to UserPreferencesManager
        onboardingManager.personalEnergyPeaks = peakHours
        onboardingManager.personalEnergySlugs = lowHours
        
        AppLogger.info("[ONBOARDING] Saved energy patterns: \(peakHours.count) peak hours, \(lowHours.count) low hours", category: .general)
    }
    
    private func loadExistingData() {
        // Load existing hours and map them to slots
        let existingPeakHours = Set(onboardingManager.personalEnergyPeaks)
        let existingLowHours = Set(onboardingManager.personalEnergySlugs)
        
        // Find which slots contain these hours
        for slot in timeSlots {
            let slotHours = Set(slot.hours)
            if !slotHours.isDisjoint(with: existingPeakHours) {
                selectedPeakSlots.insert(slot.index)
            }
            if !slotHours.isDisjoint(with: existingLowHours) {
                selectedLowSlots.insert(slot.index)
            }
        }
    }
}

// MARK: - Time Slot Button
struct TimeSlotButton: View {
    let timeRange: String
    let isSelected: Bool
    let color: Color
    let isOtherModeSelected: Bool
    let action: () -> Void
    
    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Text(timeRange)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(isSelected ? .white : (isOtherModeSelected ? color.opacity(0.7) : .primary))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                
                if isSelected {
                    Text("✓")
                        .font(.subheadline)
                        .foregroundColor(.white)
                } else if isOtherModeSelected {
                    // Show a subtle indicator that it's selected in the other mode
                    Circle()
                        .fill(color.opacity(0.3))
                        .frame(width: 8, height: 8)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 70) // Make buttons taller
            .padding(.vertical, 12)
            .padding(.horizontal, 8)
            .background(isSelected ? color : (isOtherModeSelected ? color.opacity(0.15) : Color.gray.opacity(0.1)))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(
                        isSelected ? color : (isOtherModeSelected ? color.opacity(0.5) : Color.gray.opacity(0.3)),
                        lineWidth: isSelected ? 2 : (isOtherModeSelected ? 1.5 : 2)
                    )
            )
            .cornerRadius(16)
            .shadow(radius: isSelected ? 6 : (isOtherModeSelected ? 2 : 2))
            .scaleEffect(isSelected ? 1.02 : 1.0)
        }
        .buttonStyle(PlainButtonStyle())
    }
}
