import SwiftUI

// MARK: - Loading State Components
// Consistent loading states across the app

struct LoadingStateView: View {
    let message: String
    let showProgress: Bool
    let progress: Double?
    
    init(message: String = "Loading...", showProgress: Bool = false, progress: Double? = nil) {
        self.message = message
        self.showProgress = showProgress
        self.progress = progress
    }
    
    var body: some View {
        VStack(spacing: Spacing.md) {
            // Loading indicator
            if showProgress, let progress = progress {
                ProgressView(value: progress)
                    .progressViewStyle(LinearProgressViewStyle(tint: .primaryRed))
                    .frame(width: 200)
            } else {
                ProgressView()
                    .progressViewStyle(CircularProgressViewStyle(tint: .primaryRed))
                    .scaleEffect(1.2)
            }
            
            // Loading message
            Text(message)
                .font(.bodySecondary)
                .foregroundColor(.textSecondary)
                .multilineTextAlignment(.center)
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Skeleton Loading Components
struct SkeletonView: View {
    let width: CGFloat?
    let height: CGFloat
    let cornerRadius: CGFloat
    
    init(width: CGFloat? = nil, height: CGFloat = 20, cornerRadius: CGFloat = 8) {
        self.width = width
        self.height = height
        self.cornerRadius = cornerRadius
    }
    
    @State private var isAnimating = false
    
    var body: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    gradient: Gradient(colors: [
                        Color.gray.opacity(0.3),
                        Color.gray.opacity(0.1),
                        Color.gray.opacity(0.3)
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(width: width, height: height)
            .cornerRadius(cornerRadius)
            .opacity(isAnimating ? 0.3 : 0.7)
            .animation(
                Animation.easeInOut(duration: 1.0)
                    .repeatForever(autoreverses: true),
                value: isAnimating
            )
            .onAppear {
                isAnimating = true
            }
    }
}

// MARK: - Card Skeleton
struct CardSkeletonView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            // Header skeleton
            HStack {
                SkeletonView(width: 40, height: 40, cornerRadius: 20)
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    SkeletonView(width: 120, height: 16)
                    SkeletonView(width: 80, height: 12)
                }
                Spacer()
            }
            
            // Content skeleton
            VStack(alignment: .leading, spacing: Spacing.sm) {
                SkeletonView(width: nil, height: 14)
                SkeletonView(width: 200, height: 14)
                SkeletonView(width: 150, height: 14)
            }
            
            // Button skeleton
            SkeletonView(width: 100, height: 32, cornerRadius: 16)
        }
        .padding(Spacing.md)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.cardBackground)
        )
    }
}

// MARK: - List Skeleton
struct ListSkeletonView: View {
    let itemCount: Int
    
    init(itemCount: Int = 3) {
        self.itemCount = itemCount
    }
    
    var body: some View {
        VStack(spacing: Spacing.md) {
            ForEach(0..<itemCount, id: \.self) { _ in
                CardSkeletonView()
            }
        }
    }
}

// MARK: - Specific Loading States
extension LoadingStateView {
    /// Loading state for energy data calculation
    static func calculatingEnergy() -> LoadingStateView {
        LoadingStateView(
            message: "Calculating your energy patterns...",
            showProgress: false
        )
    }
    
    /// Loading state for goal progress calculation
    static func calculatingProgress() -> LoadingStateView {
        LoadingStateView(
            message: "Updating your progress...",
            showProgress: false
        )
    }
    
    /// Loading state for data export
    static func exportingData(progress: Double) -> LoadingStateView {
        LoadingStateView(
            message: "Preparing your data...",
            showProgress: true,
            progress: progress
        )
    }
    
    /// Loading state for HealthKit data
    static func loadingHealthData() -> LoadingStateView {
        LoadingStateView(
            message: "Loading your health data...",
            showProgress: false
        )
    }
    
    /// Loading state for calendar sync
    static func syncingCalendar() -> LoadingStateView {
        LoadingStateView(
            message: "Syncing with your calendar...",
            showProgress: false
        )
    }
}

// MARK: - Preview
struct LoadingStateView_Previews: PreviewProvider {
    static var previews: some View {
        VStack(spacing: Spacing.lg) {
            LoadingStateView()
            
            LoadingStateView.exportingData(progress: 0.6)
            
            CardSkeletonView()
            
            ListSkeletonView(itemCount: 2)
        }
        .padding()
    }
}
