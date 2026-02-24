import SwiftUI

// MARK: - Avatar View
struct AvatarView: View {
    let healthData: HealthData
    let currentTime: Date
    let lastAction: ActionType?
    let pillarScores: PillarScores
    
    @State private var currentAction: AvatarAction = .idle
    @State private var mood: AvatarMood = .neutral
    @State private var message: String = ""
    @State private var config: AvatarConfig = .default
    @State private var showCustomizer = false
    
    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 16) {
                // Avatar Circle
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: mood.gradient,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 96, height: 96)
                        .shadow(color: .black.opacity(0.2), radius: 8, x: 0, y: 4)
                    
                    AnimatedAvatarView(
                        config: config,
                        currentAction: currentAction,
                        mood: mood
                    )
                    .frame(width: 80, height: 80)
                }
                .onTapGesture {
                    showCustomizer = true
                }
                
                // Message and Pillars
                VStack(alignment: .leading, spacing: 12) {
                    // Avatar Message
                    Text(message)
                        .font(.body)
                        .foregroundColor(.primary)
                        .lineLimit(2)
                    
                    // Pillar Bars
                    PillarBarsView(scores: pillarScores)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(24)
            .background(
                RoundedRectangle(cornerRadius: 24)
                    .fill(.white.opacity(0.7))
                    .background(.ultraThinMaterial)
                    .cornerRadius(24)
                    .shadow(color: .black.opacity(0.1), radius: 16, x: 0, y: 4)
            )
        }
        .onChange(of: lastAction) { action in
            handleActionChange(action)
        }
        .onChange(of: healthData) { _ in
            updateMoodAndMessage()
        }
        .onAppear {
            updateMoodAndMessage()
        }
        .sheet(isPresented: $showCustomizer) {
            AvatarCustomizerView(config: $config)
        }
    }
    
    private func handleActionChange(_ action: ActionType?) {
        guard let action = action else { return }
        
        switch action {
        case .water: currentAction = .drinking
        case .meals: currentAction = .eating
        case .coffee: currentAction = .coffee
        case .exercise: currentAction = .exercising
        case .sleep: currentAction = .sleeping
        case .light: currentAction = .light
        case .recovery: currentAction = .recovery
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if healthData.isSleeping {
                currentAction = .sleeping
            } else {
                currentAction = .idle
            }
        }
    }
    
    private func updateMoodAndMessage() {
        // Handle sleeping state
        if healthData.isSleeping {
            currentAction = .sleeping
            mood = .neutral
            message = "Zzz... I'm sleeping peacefully!"
            return
        } else if currentAction == .sleeping {
            currentAction = .idle
        }
        
        // Calculate mood based on health data
        let hour = Calendar.current.component(.hour, from: currentTime)
        let waterToday = healthData.water.reduce(0, +)
        let mealsToday = healthData.meals.filter { $0 > 0 }.count
        
        // Determine mood
        if waterToday < 4 && hour > 12 {
            mood = .thirsty
            message = "I'm thirsty! I need more water!"
        } else if mealsToday == 0 && hour > 12 {
            mood = .hungry
            message = "I'm hungry! When are we eating?"
        } else if waterToday >= 8 && mealsToday >= 3 {
            mood = .happy
            message = "Feeling great! We're staying healthy!"
        } else if waterToday < 2 && mealsToday < 2 && hour > 15 {
            mood = .sad
            message = "I'm not feeling my best... Let's drink some water!"
        } else {
            mood = .neutral
            message = "Let's keep up with our healthy habits!"
        }
    }
}

// MARK: - Pillar Bars View
struct PillarBarsView: View {
    let scores: PillarScores
    
    var body: some View {
        VStack(spacing: 8) {
            // Metabolic Pillar
            PillarBarRow(
                name: "Metabolic",
                score: scores.metabolic,
                color: .orange,
                icon: "🔥"
            )
            
            // Circadian Pillar
            PillarBarRow(
                name: "Circadian",
                score: scores.circadian,
                color: .indigo,
                icon: "🌙"
            )
            
            // Neural Pillar
            PillarBarRow(
                name: "Neural",
                score: scores.neural,
                color: .purple,
                icon: "🧠"
            )
            
            // Overall Energy Score
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.2), lineWidth: 6)
                        .frame(width: 48, height: 48)
                    
                    Circle()
                        .trim(from: 0, to: scores.overall / 100)
                        .stroke(
                            scores.overallColor,
                            style: StrokeStyle(lineWidth: 6, lineCap: .round)
                        )
                        .frame(width: 48, height: 48)
                        .rotationEffect(.degrees(-90))
                    
                    Text("\(Int(scores.overall))")
                        .font(.caption)
                        .fontWeight(.bold)
                        .foregroundColor(scores.overallColor)
                }
                
                VStack(alignment: .leading, spacing: 2) {
                    Text("Overall Energy")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(Int(scores.overall))%")
                        .font(.caption)
                        .fontWeight(.semibold)
                        .foregroundColor(scores.overallColor)
                }
            }
        }
    }
}

// MARK: - Pillar Bar Row
struct PillarBarRow: View {
    let name: String
    let score: Double
    let color: Color
    let icon: String
    
    var body: some View {
        HStack(spacing: 8) {
            Text(icon)
                .font(.caption)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(.caption)
                    .foregroundColor(.secondary)
                
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.gray.opacity(0.2))
                            .frame(height: 8)
                        
                        RoundedRectangle(cornerRadius: 4)
                            .fill(color)
                            .frame(width: geometry.size.width * (score / 100), height: 8)
                    }
                }
                .frame(height: 8)
            }
            
            Text("\(Int(score))%")
                .font(.caption2)
                .fontWeight(.medium)
                .foregroundColor(color)
                .frame(width: 32, alignment: .trailing)
        }
    }
}

// MARK: - Avatar Customizer
struct AvatarCustomizerView: View {
    @Binding var config: AvatarConfig
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        NavigationView {
            Form {
                Section("Avatar Type") {
                    Picker("Type", selection: $config.type) {
                        Text("Blob").tag(AvatarConfig.AvatarType.blob)
                        Text("Cat").tag(AvatarConfig.AvatarType.cat)
                        Text("Robot").tag(AvatarConfig.AvatarType.robot)
                        Text("Human").tag(AvatarConfig.AvatarType.human)
                    }
                    .pickerStyle(.segmented)
                }
                
                Section("Hair Style") {
                    Picker("Style", selection: $config.hairStyle) {
                        Text("Short").tag(AvatarConfig.HairStyle.short)
                        Text("Long").tag(AvatarConfig.HairStyle.long)
                        Text("Bald").tag(AvatarConfig.HairStyle.bald)
                        Text("Curly").tag(AvatarConfig.HairStyle.curly)
                    }
                    .pickerStyle(.segmented)
                }
                
                Section("Preview") {
                    HStack {
                        Spacer()
                        AnimatedAvatarView(
                            config: config,
                            currentAction: .idle,
                            mood: .happy
                        )
                        .frame(width: 100, height: 100)
                        Spacer()
                    }
                    .padding()
                }
            }
            .navigationTitle("Customize Avatar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }
}
