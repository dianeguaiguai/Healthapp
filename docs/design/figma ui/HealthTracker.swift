import SwiftUI
import Combine

// MARK: - Main Content View
struct HealthTrackerView: View {
    @StateObject private var viewModel = HealthTrackerViewModel()
    @State private var showQuickGuide = false
    
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Avatar Section
                AvatarView(
                    healthData: viewModel.healthData,
                    currentTime: viewModel.currentTime,
                    lastAction: viewModel.lastAction,
                    pillarScores: viewModel.pillarScores
                )
                .padding(.top, 16)
                .padding(.horizontal, 16)
                
                // FAB Section
                FABSectionView(
                    healthData: viewModel.healthData,
                    currentTime: viewModel.currentTime,
                    onFABClick: viewModel.handleFABClick
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 24)
            }
        }
        .background(
            LinearGradient(
                colors: [
                    Color(red: 0.93, green: 0.94, blue: 1.0),
                    Color(red: 0.98, green: 0.94, blue: 1.0),
                    Color(red: 1.0, green: 0.94, blue: 0.98)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
        )
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    Button("Add Demo Data") {
                        viewModel.addDemoData()
                    }
                    Button("Reset All", role: .destructive) {
                        viewModel.resetData()
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .navigationTitle("Health Tracker")
        .onAppear {
            viewModel.startTimer()
        }
    }
}

// MARK: - View Model
@MainActor
class HealthTrackerViewModel: ObservableObject {
    @Published var healthData: HealthData
    @Published var currentTime: Date = Date()
    @Published var lastAction: ActionType?
    
    private var timer: Timer?
    private let store = HealthDataStore.shared
    
    init() {
        self.healthData = store.getData()
    }
    
    var pillarScores: PillarScores {
        calculatePillarScores(healthData: healthData, currentTime: currentTime)
    }
    
    func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { [weak self] _ in
            self?.currentTime = Date()
        }
    }
    
    func handleFABClick(_ type: ActionType) {
        let hour = Calendar.current.component(.hour, from: currentTime)
        
        switch type {
        case .water:
            store.addWaterIntake(hour: hour)
        case .meals:
            store.addMeal(hour: hour)
        case .coffee:
            store.addCoffee(hour: hour)
        case .exercise:
            store.addExercise(hour: hour)
        case .sleep:
            store.toggleSleep()
        case .light:
            store.addLightExposure(hour: hour)
        case .recovery:
            store.addRecovery(hour: hour)
        }
        
        lastAction = type
        healthData = store.getData()
        
        // Clear action after animation
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) { [weak self] in
            self?.lastAction = nil
        }
    }
    
    func resetData() {
        store.reset()
        healthData = store.getData()
    }
    
    func addDemoData() {
        store.addWaterIntake(hour: 8)
        store.addWaterIntake(hour: 10)
        store.addWaterIntake(hour: 14)
        store.addWaterIntake(hour: 16)
        store.addMeal(hour: 8)
        store.addMeal(hour: 13)
        store.addMeal(hour: 19)
        store.addCoffee(hour: 10)
        store.addExercise(hour: 7)
        store.addLightExposure(hour: 8)
        store.addLightExposure(hour: 16)
        store.addRecovery(hour: 20)
        healthData = store.getData()
    }
    
    deinit {
        timer?.invalidate()
    }
}

// MARK: - Action Type
enum ActionType: String, Codable {
    case water, meals, coffee, exercise, sleep, light, recovery
    
    var emoji: String {
        switch self {
        case .water: return "💧"
        case .meals: return "🍽️"
        case .coffee: return "☕"
        case .exercise: return "💪"
        case .sleep: return "😴"
        case .light: return "☀️"
        case .recovery: return "🧘"
        }
    }
    
    var label: String {
        switch self {
        case .water: return "Water"
        case .meals: return "Meals"
        case .coffee: return "Coffee"
        case .exercise: return "Exercise"
        case .sleep: return "Sleep"
        case .light: return "Light Exposure"
        case .recovery: return "Recovery"
        }
    }
    
    var color: Color {
        switch self {
        case .water: return .cyan
        case .meals: return .orange
        case .coffee: return Color(red: 0.78, green: 0.58, blue: 0.27)
        case .exercise: return .purple
        case .sleep: return .indigo
        case .light: return .yellow
        case .recovery: return .green
        }
    }
}

// MARK: - Preview
struct HealthTrackerView_Previews: PreviewProvider {
    static var previews: some View {
        NavigationView {
            HealthTrackerView()
        }
    }
}