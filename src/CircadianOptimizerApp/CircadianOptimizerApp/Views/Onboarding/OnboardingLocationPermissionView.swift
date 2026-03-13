import SwiftUI
import HealthKit

/// Location permission screen for onboarding flow
struct OnboardingLocationPermissionView: View {
    @ObservedObject private var permissionManager = PermissionManagerV2.shared
    @State private var isRequesting = false
    @State private var permissionStep: PermissionStep = .initial
    @State private var isAnalyzing = false
    @State private var lightExposureAnalysis: LightExposure30DayAnalysis?

    let onNext: () -> Void
    let onBack: () -> Void

    enum PermissionStep {
        case initial        // Show permission request
        case granted        // Permission granted
        case denied         // Permission denied
    }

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

                if permissionStep == .initial {
                    LocationBeforeState(
                        isLoading: isRequesting,
                        onEnable: requestPermission,
                        onSkip: skip
                    )
                } else {
                    LocationAfterState(
                        isGranted: permissionStep == .granted,
                        lightExposureAnalysis: lightExposureAnalysis,
                        isAnalyzing: isAnalyzing,
                        onNext: onNext
                    )
                }
            }
            .padding()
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
            // Check if permission was already granted
            if permissionManager.locationState == .granted {
                permissionStep = .granted
            } else if permissionManager.locationState == .denied {
                permissionStep = .denied
            }
        }
    }

    private func requestPermission() {
        guard !isRequesting else { return }

        isRequesting = true
        AppLogger.info("📍 User initiated location permission request during onboarding", category: .permissions)

        Task {
            // Step 1: Request timeInDaylight HealthKit permission (iOS 17+)
            if #available(iOS 17.0, *) {
                if let type = HKQuantityType.quantityType(forIdentifier: .timeInDaylight) {
                    try? await HealthKitManager.shared.healthStoreAccess.requestAuthorization(toShare: [], read: [type])
                }
            }

            // Step 2: Request location permission
            let granted = await permissionManager.requestLocationPermission()

            await MainActor.run {
                isRequesting = false

                if granted {
                    permissionManager.locationEnabled = true
                    permissionStep = .granted
                    AppLogger.info("📍 Location permission granted during onboarding", category: .permissions)
                    // Force location update to get coordinates for sunrise/sunset
                    LocationManager.shared.forceLocationUpdate()
                    // Analyze 30 days of light exposure data
                    Task {
                        await analyze30DayLightExposure()
                    }
                } else {
                    permissionManager.locationEnabled = false
                    permissionStep = .denied
                    AppLogger.info("📍 Location permission denied during onboarding", category: .permissions)
                }
            }
        }
    }

    private func skip() {
        permissionManager.locationEnabled = false
        onNext()
    }
    
    private func analyze30DayLightExposure() async {
        await MainActor.run {
            isAnalyzing = true
        }
        
        let analyzer = PermissionDataAnalyzer.shared
        let analysis = await analyzer.analyzeLightExposure30Days()
        
        await MainActor.run {
            lightExposureAnalysis = analysis
            isAnalyzing = false
        }
    }
}

// MARK: - Before State
struct LocationBeforeState: View {
    let isLoading: Bool
    let onEnable: () -> Void
    let onSkip: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            // Title
            VStack(alignment: .leading, spacing: 8) {
                Text("Connect Location Services")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text("Get personalized insights from your location and weather")
                    .foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            // Icon
            ZStack {
                LinearGradient(
                    colors: [Color.blue, Color.cyan],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .frame(width: 128, height: 128)
                .cornerRadius(32)
                .shadow(color: .blue.opacity(0.3), radius: 16, y: 8)

                Image(systemName: "location.fill")
                    .font(.system(size: 64))
                    .foregroundColor(.white)
            }
            .frame(maxWidth: .infinity)

            // Benefits
            VStack(spacing: 16) {
                Text("What we'll track:")
                    .font(.headline)
                    .frame(maxWidth: .infinity, alignment: .leading)

                LocationBenefitRow(
                    icon: "🌅",
                    title: "Precise Light Timing",
                    description: "Get recommendations based on your actual sunrise and sunset times"
                )
                LocationBenefitRow(
                    icon: "🌙",
                    title: "Better Sleep Schedule",
                    description: "Optimize your bedtime based on natural light cycles in your location"
                )
                LocationBenefitRow(
                    icon: "📍",
                    title: "Personalized for You",
                    description: "Recommendations adapt when you travel or move to different locations"
                )
                LocationBenefitRow(
                    icon: "☁️",
                    title: "Dynamic Sky Habitat",
                    description: "Your home screen reflects real weather and time of day for your location"
                )
            }
            .padding()
            .background(Color.white)
            .cornerRadius(24)
            .shadow(color: .black.opacity(0.1), radius: 16, y: 8)

            // Privacy note
            HStack(spacing: 8) {
                Text("🔒")
                Text("**Your privacy matters.** Location data stays on your device and is encrypted. We never share your location information.")
                    .font(.subheadline)
                    .foregroundColor(Color.blue.opacity(0.9))
            }
            .padding()
            .background(Color.blue.opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.blue.opacity(0.3), lineWidth: 2)
            )
            .cornerRadius(16)

            // Buttons
            VStack(spacing: 12) {
                if isLoading {
                    HStack(spacing: 12) {
                        ProgressView()
                            .tint(.white)
                        Text("Connecting...")
                            .fontWeight(.semibold)
                            .foregroundColor(.white)
                    }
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
                } else {
                    Button(action: onEnable) {
                        Text("Enable Location Services")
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
                }

                Button(action: onSkip) {
                    Text("Skip for now")
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                        .padding(.vertical, 12)
                }
            }
        }
    }
}

// MARK: - After State
struct LocationAfterState: View {
    let isGranted: Bool
    let lightExposureAnalysis: LightExposure30DayAnalysis?
    let isAnalyzing: Bool
    let onNext: () -> Void
    
    @State private var sunriseTime: Date?
    @State private var sunsetTime: Date?
    @State private var isLoadingSunriseSunset = false

    var body: some View {
        VStack(spacing: 24) {
            // Success icon
            ZStack {
                Circle()
                    .fill(isGranted ? Color.green : Color.orange)
                    .frame(width: 128, height: 128)
                    .shadow(color: (isGranted ? Color.green : Color.orange).opacity(0.3), radius: 16, y: 8)

                Image(systemName: isGranted ? "checkmark" : "info")
                    .font(.system(size: 64, weight: .bold))
                    .foregroundColor(.white)
            }
            .scaleEffect(1.0)
            .animation(.spring(response: 0.6, dampingFraction: 0.6), value: isGranted)

            // Title
            VStack(spacing: 8) {
                Text(isGranted ? "Connected!" : "Location Disabled")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                Text(isGranted ?
                     "We'll use your location to provide personalized sunrise, sunset, and weather insights" :
                     "You can enable location services later in Settings if you change your mind")
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }

            // Data cards (only show if granted)
            if isGranted {
                if isAnalyzing {
                    VStack(spacing: 16) {
                        ProgressView()
                            .tint(.blue)
                        Text("Analyzing your light exposure data...")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding()
                } else {
                    VStack(spacing: 12) {
                        // Light Exposure Analysis (30 days)
                        if let light = lightExposureAnalysis, light.hasData {
                            LocationDataCard(
                                icon: "☀️",
                                label: "Morning Light Exposure",
                                value: formatLightMinutes(light.averageMorningMinutes),
                                sublabel: "Past 30 days average",
                                color: .orange
                            )
                        }
                        
                        if isLoadingSunriseSunset {
                            LocationDataCard(
                                icon: "🌅",
                                label: "Sunrise/Sunset",
                                value: "Loading...",
                                sublabel: "Fetching from weather API",
                                color: .orange
                            )
                        } else {
                            if let sunrise = sunriseTime {
                                LocationDataCard(
                                    icon: "🌅",
                                    label: "Sunrise Time",
                                    value: formatTime(sunrise),
                                    sublabel: "Today",
                                    color: .orange
                                )
                            }
                            
                            if let sunset = sunsetTime {
                                LocationDataCard(
                                    icon: "🌇",
                                    label: "Sunset Time",
                                    value: formatTime(sunset),
                                    sublabel: "Today",
                                    color: .purple
                                )
                            }
                        }
                    }
                }
            }

            // Success message
            HStack(spacing: 8) {
                Text("✨")
                Text(isGranted ?
                     "**Great!** We'll use this to provide personalized energy recommendations based on your location." :
                     "**No problem!** You can still use the app with manual location entry.")
                    .font(.subheadline)
                    .foregroundColor((isGranted ? Color.green : Color.orange).opacity(0.9))
            }
            .padding()
            .background((isGranted ? Color.green : Color.orange).opacity(0.1))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke((isGranted ? Color.green : Color.orange).opacity(0.3), lineWidth: 2)
            )
            .cornerRadius(16)

            // Continue button
            Button(action: onNext) {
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
        }
        .onAppear {
            if isGranted {
                loadSunriseSunset()
            }
        }
    }
    
    /// ✅ FIX: Query sunrise/sunset from weather API
    private func loadSunriseSunset() {
        guard !isLoadingSunriseSunset else { return }
        
        isLoadingSunriseSunset = true
        
        Task {
            let (sunrise, sunset) = await LocationManager.shared.getSunriseSunset(for: Date())
            
            await MainActor.run {
                self.sunriseTime = sunrise
                self.sunsetTime = sunset
                self.isLoadingSunriseSunset = false
            }
        }
    }
    
    private func formatTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
    
    private func formatLightMinutes(_ minutes: Double) -> String {
        let wholeMinutes = Int(minutes)
        if wholeMinutes >= 60 {
            let hours = wholeMinutes / 60
            let mins = wholeMinutes % 60
            return "\(hours)h \(mins)m"
        } else {
            return "\(wholeMinutes) min"
        }
    }
}

// MARK: - Supporting Views
struct LocationBenefitRow: View {
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(icon)
                .font(.title2)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .fontWeight(.semibold)
                Text(description)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct LocationDataCard: View {
    let icon: String
    let label: String
    let value: String
    let sublabel: String
    let color: Color

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                RoundedRectangle(cornerRadius: 16)
                    .fill(color)
                    .frame(width: 56, height: 56)

                Text(icon)
                    .font(.title2)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Text(value)
                    .font(.title2)
                    .fontWeight(.bold)
                Text(sublabel)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            Spacer()

            Image(systemName: "checkmark")
                .foregroundColor(.green)
                .font(.title3)
        }
        .padding()
        .background(Color.white)
        .cornerRadius(16)
        .shadow(radius: 8)
    }
}

// MARK: - Preview
struct OnboardingLocationPermissionView_Previews: PreviewProvider {
    static var previews: some View {
        OnboardingLocationPermissionView(
            onNext: {},
            onBack: {}
        )
    }
}
