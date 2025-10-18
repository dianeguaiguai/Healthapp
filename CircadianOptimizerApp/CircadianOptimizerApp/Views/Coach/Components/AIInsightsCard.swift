import SwiftUI

// MARK: - AI Insights Card
/// Displays AI-powered pattern detection and personalized recommendations
/// NO action buttons - insights only (actions are in Home tab)
struct AIInsightsCard: View {
    @EnvironmentObject var focusBlockManager: FocusBlockManager
    @ObservedObject private var patternDetector = PatternDetector()
    
    @State private var showAllPatternsModal = false
    @State private var isAnalyzing = false
    
    private let minimumBlocksForInsights = 10
    
    var body: some View {
        CardView {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack {
                    Image(systemName: "brain.head.profile")
                        .foregroundColor(.purple)
                        .font(.title2)
                    
                    Text("AI Insights")
                        .font(.headline)
                        .fontWeight(.semibold)
                    
                    Spacer()
                    
                    if isAnalyzing {
                        ProgressView()
                            .scaleEffect(0.8)
                    }
                }
                
                // Content
                if isAnalyzing && patternDetector.insights.isEmpty {
                    // Loading skeleton
                    loadingSkeletonView
                } else if hasEnoughData {
                    if let topInsight = patternDetector.getTopInsight() {
                        // Top insight display
                        VStack(alignment: .leading, spacing: 14) {
                            // Insight type badge
                            HStack(spacing: 6) {
                                Image(systemName: topInsight.type.icon)
                                    .font(.caption)
                                    .foregroundColor(topInsight.type.color)
                                
                                Text(topInsight.title)
                                    .font(.subheadline)
                                    .fontWeight(.semibold)
                                    .foregroundColor(.primary)
                            }
                            
                            // Explanation
                            Text(topInsight.explanation)
                                .font(.footnote)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            
                            // Expected impact
                            if let impact = topInsight.expectedImpact {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.up.circle.fill")
                                        .foregroundColor(.emeraldGreen)
                                        .font(.caption)
                                    
                                    Text("Expected improvement: +\(impact)%")
                                        .font(.caption)
                                        .fontWeight(.medium)
                                        .foregroundColor(.emeraldGreen)
                                }
                            }
                            
                            // Confidence bar
                            ConfidenceBar(confidence: topInsight.confidence)
                            
                            // Data points
                            Text("Based on \(topInsight.dataPoints) completed blocks")
                                .font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        .padding(16)
                        .background(topInsight.type.color.opacity(0.08))
                        .cornerRadius(12)
                        
                        // Other patterns
                        if patternDetector.hasMoreInsights() {
                            Divider()
                            
                            VStack(alignment: .leading, spacing: 10) {
                                Text("Other Patterns Detected")
                                    .font(.caption)
                                    .fontWeight(.medium)
                                    .foregroundColor(.secondary)
                                
                                ForEach(patternDetector.getOtherInsights().prefix(2)) { insight in
                                    HStack(alignment: .top, spacing: 8) {
                                        Image(systemName: insight.type.icon)
                                            .font(.caption)
                                            .foregroundColor(insight.type.color)
                                            .frame(width: 16)
                                        
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(insight.title)
                                                .font(.caption)
                                                .foregroundColor(.primary)
                                            
                                            Text(insight.confidenceLevel + " confidence")
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                        
                                        Spacer()
                                        
                                        Text("\(Int(insight.confidence * 100))%")
                                            .font(.caption)
                                            .fontWeight(.medium)
                                            .foregroundColor(insight.type.color)
                                    }
                                }
                            }
                            
                            // View all button (prominent CTA)
                            Button(action: {
                                HapticManager.shared.notification(type: .success)
                                showAllPatternsModal = true
                            }) {
                                HStack {
                                    Text("View All Patterns")
                                        .font(.subheadline)
                                        .fontWeight(.semibold)
                                    Spacer()
                                    Image(systemName: "arrow.right.circle.fill")
                                        .font(.subheadline)
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 12)
                                .background(
                                    LinearGradient(
                                        gradient: Gradient(colors: [.purple, .purple.opacity(0.8)]),
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                .cornerRadius(12)
                            }
                            .padding(.top, 8)
                        }
                    } else {
                        // No patterns detected (but has enough data)
                        noPatternDetectedView
                    }
                } else {
                    // Empty state - not enough data
                    emptyStateView
                }
            }
            .padding(20)
        }
        .sheet(isPresented: $showAllPatternsModal) {
            AllPatternsModal(insights: patternDetector.insights)
        }
        .onAppear {
            analyzePatterns()
        }
        .onChange(of: focusBlockManager.focusBlocks.count) {
            analyzePatterns()
        }
    }
    
    // MARK: - Computed Properties
    
    private var hasEnoughData: Bool {
        let completedBlocks = focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }
        return completedBlocks.count >= minimumBlocksForInsights
    }
    
    // MARK: - Views
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "chart.line.uptrend.xyaxis")
                .font(.system(size: 48))
                .foregroundColor(.secondary.opacity(0.5))
            
            VStack(spacing: 8) {
                Text("AI Learning in Progress")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)
                
                Text("Complete \(minimumBlocksForInsights - focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }.count) more blocks to unlock personalized AI insights")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
    
    private var noPatternDetectedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 40))
                .foregroundColor(.emeraldGreen)

            VStack(spacing: 8) {
                Text("Great Performance!")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.primary)

                Text("No significant patterns detected. Your focus blocks are well-optimized!")
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
    }

    private var loadingSkeletonView: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Title skeleton
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.2))
                .frame(width: 150, height: 16)

            // Content skeleton lines
            VStack(spacing: 8) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(height: 12)

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(height: 12)

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.secondary.opacity(0.15))
                    .frame(width: 200, height: 12)
            }

            // Confidence bar skeleton
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.2))
                .frame(height: 8)
                .padding(.top, 4)

            // Data points skeleton
            RoundedRectangle(cornerRadius: 4)
                .fill(Color.secondary.opacity(0.15))
                .frame(width: 120, height: 10)
        }
        .padding(16)
        .background(Color.purple.opacity(0.05))
        .cornerRadius(12)
        .shimmer()
    }

    // MARK: - Methods
    
    private func analyzePatterns() {
        isAnalyzing = true
        
        // Simulate async analysis (in real app, this could be background processing)
        DispatchQueue.global(qos: .userInitiated).async {
            let completedBlocks = focusBlockManager.focusBlocks.filter { !$0.wasStoppedEarly }
            let insights = patternDetector.analyzePatterns(blocks: completedBlocks)
            
            DispatchQueue.main.async {
                patternDetector.insights = insights
                isAnalyzing = false
            }
        }
    }
}

// MARK: - All Patterns Modal
struct AllPatternsModal: View {
    @Environment(\.presentationMode) var presentationMode
    let insights: [AIInsight]
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 20) {
                    ForEach(insights) { insight in
                        VStack(alignment: .leading, spacing: 14) {
                            // Header
                            HStack(spacing: 8) {
                                Image(systemName: insight.type.icon)
                                    .font(.title3)
                                    .foregroundColor(insight.type.color)
                                
                                Text(insight.title)
                                    .font(.headline)
                                    .fontWeight(.semibold)
                                
                                Spacer()
                            }
                            
                            // Explanation
                            Text(insight.explanation)
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            
                            // Expected impact
                            if let impact = insight.expectedImpact {
                                HStack(spacing: 6) {
                                    Image(systemName: "arrow.up.circle.fill")
                                        .foregroundColor(.emeraldGreen)
                                    
                                    Text("Expected improvement: +\(impact)%")
                                        .font(.subheadline)
                                        .fontWeight(.medium)
                                        .foregroundColor(.emeraldGreen)
                                }
                            }
                            
                            // Confidence
                            ConfidenceBar(confidence: insight.confidence)
                            
                            // Data points
                            Text("Based on \(insight.dataPoints) completed blocks")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(20)
                        .background(insight.type.color.opacity(0.08))
                        .cornerRadius(16)
                    }
                }
                .padding(24)
            }
            .navigationTitle("All AI Insights")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        presentationMode.wrappedValue.dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Shimmer Effect
struct ShimmerModifier: ViewModifier {
    @State private var phase: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .overlay(
                LinearGradient(
                    gradient: Gradient(colors: [
                        .clear,
                        .white.opacity(0.3),
                        .clear
                    ]),
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .offset(x: phase)
                .mask(content)
            )
            .onAppear {
                withAnimation(Animation.linear(duration: 1.5).repeatForever(autoreverses: false)) {
                    phase = 400
                }
            }
    }
}

extension View {
    func shimmer() -> some View {
        modifier(ShimmerModifier())
    }
}

// MARK: - Preview
struct AIInsightsCard_Previews: PreviewProvider {
    static var previews: some View {
        AIInsightsCard()
            .environmentObject(FocusBlockManager())
            .padding()
            .background(Color(.systemGroupedBackground))
    }
}

