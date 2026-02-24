import SwiftUI

// MARK: - Hydration Popup Manager
/// Manages the hydration reminder popup that appears when notifications fire
class HydrationPopupManager: ObservableObject {
    static let shared = HydrationPopupManager()
    
    @Published var isShowing = false
    @Published var currentMessage: String = ""
    
    private init() {}
    
    func show(message: String = "Perfect timing for water based on your energy patterns") {
        DispatchQueue.main.async { [weak self] in
            self?.currentMessage = message
            self?.isShowing = true
            // No auto-dismiss - waits for user action (250ml/500ml button or X button)
        }
    }
    
    func dismiss() {
        DispatchQueue.main.async { [weak self] in
            self?.isShowing = false
            self?.currentMessage = ""
        }
    }
}

// MARK: - Hydration Popup Card View
/// Custom popup styled like SmartSuggestionCard with glass effect and water theme
struct HydrationPopupCard: View {
    @ObservedObject var manager = HydrationPopupManager.shared
    
    var body: some View {
        if manager.isShowing {
            ZStack {
                // Semi-transparent background overlay
                Color.black.opacity(0.3)
                    .ignoresSafeArea()
                    .onTapGesture {
                        manager.dismiss()
                    }
                
                // Center popup card
                VStack(spacing: 0) {
                    GlassContainer(depth: .deep, cornerRadius: 18, isInteractive: false, waterTheme: true) {
                        VStack(alignment: .leading, spacing: 16) {
                            // Header
                            HStack {
                                WaterDropletContainer(size: 60, intensity: .gentle) {
                                    Image(systemName: "drop.fill")
                                        .font(.system(size: 24))
                                        .foregroundColor(.crystalBlue)
                                }
                                
                                Text("Hydration Reminder")
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.oceanDeep)
                                
                                Spacer()
                                
                                // Dismiss button
                                Button(action: {
                                    manager.dismiss()
                                }) {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title3)
                                        .foregroundColor(.secondary)
                                }
                            }
                            
                            // Message
                            Text(manager.currentMessage)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            
                            // Action buttons
                            HStack(spacing: 12) {
                                Button(action: {
                                    HydrationManager.shared.logHydration(amount: 250)
                                    HapticManager.shared.playSuccess()
                                    manager.dismiss()
                                }) {
                                    Text("250ml")
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(
                                            LinearGradient(
                                                gradient: Gradient(colors: [Color.crystalBlue, Color.crystalBlue.opacity(0.8)]),
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .cornerRadius(12)
                                }
                                
                                Button(action: {
                                    HydrationManager.shared.logHydration(amount: 500)
                                    HapticManager.shared.playSuccess()
                                    manager.dismiss()
                                }) {
                                    Text("500ml")
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                        .foregroundColor(.white)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 12)
                                        .background(
                                            LinearGradient(
                                                gradient: Gradient(colors: [Color.crystalBlue, Color.crystalBlue.opacity(0.8)]),
                                                startPoint: .leading,
                                                endPoint: .trailing
                                            )
                                        )
                                        .cornerRadius(12)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .transition(.scale.combined(with: .opacity))
                    .animation(.spring(response: 0.4, dampingFraction: 0.8), value: manager.isShowing)
                }
            }
            .zIndex(9999) // Ensure it's on top of everything
        }
    }
}

// MARK: - Hydration Popup Overlay
/// Overlay component to be added to MainAppView
struct HydrationPopupOverlay: View {
    var body: some View {
        HydrationPopupCard()
    }
}

