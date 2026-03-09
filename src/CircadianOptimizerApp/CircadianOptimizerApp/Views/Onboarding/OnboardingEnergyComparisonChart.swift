import SwiftUI
import Foundation

/// 24-hour energy profile comparison chart for onboarding
/// Shows baseline (user's current) vs optimal (with health actions) energy profiles
/// Uses waveform style matching EnergyEvolutionChart
struct OnboardingEnergyComparisonChart: View {
    let baselineScores: [Double] // 24-hour baseline scores (raw 0-6)
    let optimalScores: [Double] // 24-hour optimal scores (raw 0-6)
    let wakeHour: Int
    let onboardingData: OnboardingHealthData? // User's actual health habits for comparison
    let report: OnboardingHealthReport? // Health report for scenario analysis
    let baselineUsesHealthKitData: Bool // Whether baseline was generated with HealthKit data (true) or questionnaire (false)
    
    // ✅ NEW: Optional scores for metrics comparison (e.g., optimized schedule profile)
    // If provided, metrics will compare baseline → metricsScores instead of baseline → optimal
    // This allows showing the boost from just the optimized schedule (like scenarios)
    let metricsScores: [Double]? // Optional: scores to use for metrics calculation
    
    // Initializer with default value for metricsScores
    init(
        baselineScores: [Double],
        optimalScores: [Double],
        wakeHour: Int,
        onboardingData: OnboardingHealthData?,
        report: OnboardingHealthReport?,
        baselineUsesHealthKitData: Bool,
        metricsScores: [Double]? = nil
    ) {
        self.baselineScores = baselineScores
        self.optimalScores = optimalScores
        self.wakeHour = wakeHour
        self.onboardingData = onboardingData
        self.report = report
        self.baselineUsesHealthKitData = baselineUsesHealthKitData
        self.metricsScores = metricsScores
    }
    
    // Convert raw scores to percentages using standard linear scaling
    // ✅ FIX: Standardize to linear (score/6.0)*100 for consistency across all components
    private var baselinePercentages: [Int] {
        // ✅ VALIDATION: Handle empty scores
        guard !baselineScores.isEmpty else {
            AppLogger.warning("📊 [CHART_VALIDATION] Baseline scores array is empty", category: .energy)
            return Array(repeating: 0, count: 24)
        }

        let percentages = baselineScores.map { scoreToPercentage($0) }
        #if DEBUG
        AppLogger.info("📊 [CHART_DEBUG] Baseline percentages: \(percentages.map { String($0) }.joined(separator: ", "))", category: .energy)
        AppLogger.info("📊 [CHART_DEBUG] Baseline max percentage: \(percentages.max() ?? 0)% (raw score: \(baselineScores.max() ?? 0.0))", category: .energy)
        #endif
        return percentages
    }

    private var optimalPercentages: [Int] {
        // ✅ VALIDATION: Handle empty scores
        guard !optimalScores.isEmpty else {
            AppLogger.warning("📊 [CHART_VALIDATION] Optimal scores array is empty", category: .energy)
            return Array(repeating: 0, count: 24)
        }

        let percentages = optimalScores.map { scoreToPercentage($0) }
        #if DEBUG
        AppLogger.info("📊 [CHART_DEBUG] Optimal percentages: \(percentages.map { String($0) }.joined(separator: ", "))", category: .energy)
        AppLogger.info("📊 [CHART_DEBUG] Optimal max percentage: \(percentages.max() ?? 0)% (raw score: \(optimalScores.max() ?? 0.0))", category: .energy)
        #endif
        return percentages
    }

    private let minPercentage: Int = 0
    private let maxPercentage: Int = 120  // ✅ Allow 120% to show peak performance (scores > 6.0)
    
    // Dedicated onboarding anchor:
    // - Prefer optimized-curve peak so onboarding "best case" can visually reach ~100%.
    // - Fallback to personalized S_GOLD, then global default.
    private var onboardingChartAnchor: Double {
        let optimizedPeak = optimalScores
            .filter { $0.isFinite && $0 > 0.5 }
            .max() ?? 0.0
        if optimizedPeak > 0.5 {
            return min(AppConstants.EnergyScoring.theoreticalMaxScore, optimizedPeak)
        }
        let sGold = UserPreferencesManager.shared.idealWorkEnergy
        if sGold.isFinite && sGold > 0.5 {
            return min(AppConstants.EnergyScoring.theoreticalMaxScore, sGold)
        }
        return AppConstants.EnergyScoring.chartNormalizationAnchor
    }

    // Convert score using onboarding-specific anchor (does not affect global chart scaling).
    // The onboarding anchor maps to 100%; values above it appear in the 100-120% elite zone.
    private func scoreToPercentage(_ score: Double) -> Int {
        guard score.isFinite else {
            AppLogger.warning("📊 [CHART_VALIDATION] Invalid score (not finite): \(score)", category: .energy)
            return 0
        }
        let percentage = (score / onboardingChartAnchor) * 100.0
        return Int(round(min(AppConstants.EnergyScoring.chartMaxPercentage, max(0.0, percentage))))
    }
    
    // Track which hours have peak performance (score > 6.0) for rocket indicators
    private var peakPerformanceHours: [Int] {
        optimalScores.enumerated().compactMap { index, score in
            score > 6.0 ? index : nil
        }
    }
    
    // Calculate hour with maximum improvement
    private var maxBoostHour: (hour: Int, improvement: Double)? {
        guard !baselineScores.isEmpty && !optimalScores.isEmpty,
              baselineScores.count == optimalScores.count else {
            return nil
        }
        
        var maxImprovement: Double = 0.0
        var maxHour: Int = 0
        
        for hour in 0..<baselineScores.count {
            let baseline = baselineScores[hour]
            let optimal = optimalScores[hour]
            let improvement = optimal - baseline
            
            if improvement > maxImprovement {
                maxImprovement = improvement
                maxHour = hour
            }
        }
        
        return maxImprovement > 0 ? (maxHour, maxImprovement) : nil
    }
    
    /// Map a sleep quality string to the estimated deep-sleep percentage shown in the legend.
    private func deepPercentLabel(forQuality quality: String) -> Int {
        switch quality {
        case "good": return 20
        case "needs improvement": return 8
        default: return 12  // "moderate" and unknown
        }
    }

    // Helper to format hour for display
    private func formatHourForDisplay(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour):00 \(period)"
    }

    // Calculate total energy improvement as area under curve (total energy capacity)
    /// Calculate percentage improvement in total energy available throughout the day
    private var totalEnergyImprovement: Int {
        // ✅ VALIDATION: Check for empty arrays
        guard !baselineScores.isEmpty else {
            AppLogger.warning("📊 [CHART_VALIDATION] Baseline scores array is empty", category: .energy)
            return 0
        }

        // ✅ FIX: Always use optimalScores for main improvement message to show full potential
        // The optimized schedule comparison should be shown separately, not in the main improvement message
        let comparisonScores = optimalScores
        guard !comparisonScores.isEmpty else {
            AppLogger.warning("📊 [CHART_VALIDATION] Comparison scores array is empty", category: .energy)
            return 0
        }

        // ✅ VALIDATION: Check array lengths match
        guard baselineScores.count == comparisonScores.count else {
            AppLogger.warning("📊 [CHART_VALIDATION] Score array length mismatch: baseline=\(baselineScores.count), comparison=\(comparisonScores.count)", category: .energy)
            return 0
        }

        // Calculate total energy capacity (area under curve - sum of all scores)
        let baselineTotal = baselineScores.reduce(0, +)
        let comparisonTotal = comparisonScores.reduce(0, +)

        // ✅ VALIDATION: Check for valid totals
        guard baselineTotal.isFinite && comparisonTotal.isFinite else {
            AppLogger.warning("📊 [CHART_VALIDATION] Invalid totals: baseline=\(baselineTotal), comparison=\(comparisonTotal)", category: .energy)
            return 0
        }

        // Calculate percentage improvement in total energy available
        if baselineTotal > 0.1 {
            let percentageBoost = ((comparisonTotal - baselineTotal) / baselineTotal) * 100.0
            // ✅ VALIDATION: Clamp to reasonable range
            let clampedBoost = max(-100.0, min(1000.0, percentageBoost))  // Allow up to 1000% improvement but prevent extreme values
            return Int(round(clampedBoost))
        } else {
            // Fallback: use absolute improvement as percentage points
            // Maximum possible total = 6.0 * 24 hours = 144.0
            let absoluteImprovement = ((comparisonTotal - baselineTotal) / (6.0 * 24.0)) * 100.0
            let clampedImprovement = max(-100.0, min(100.0, absoluteImprovement))  // Clamp to -100% to +100%
            return Int(round(clampedImprovement))
        }
    }
    
    // Calculate health action impacts by hour
    private var healthActionImpacts: [HealthActionImpact] {
        calculateHealthActionImpacts()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // ✅ DEBUG: Log chart data on every render
            let _ = {
                AppLogger.info("📊 [CHART_RENDER] Chart body rendering:", category: .energy)
                AppLogger.info("📊 [CHART_RENDER]   Baseline scores: \(baselineScores.count) hours, isEmpty: \(baselineScores.isEmpty)", category: .energy)
                AppLogger.info("📊 [CHART_RENDER]   Optimal scores: \(optimalScores.count) hours, isEmpty: \(optimalScores.isEmpty)", category: .energy)
                if !baselineScores.isEmpty {
                    let baselineAvg = baselineScores.reduce(0, +) / Double(baselineScores.count)
                    AppLogger.info("📊 [CHART_RENDER]   Baseline avg: \(String(format: "%.2f", baselineAvg))", category: .energy)
                }
                if !optimalScores.isEmpty {
                    let optimalAvg = optimalScores.reduce(0, +) / Double(optimalScores.count)
                    AppLogger.info("📊 [CHART_RENDER]   Optimal avg: \(String(format: "%.2f", optimalAvg))", category: .energy)
                }
                AppLogger.info("📊 [CHART_RENDER]   Onboarding anchor: \(String(format: "%.2f", onboardingChartAnchor))", category: .energy)
            }()
            
            // Header + legend
            VStack(alignment: .leading, spacing: 10) {
                Text("Your Energy Profile")
                    .font(.headline)
                    .foregroundColor(.white)

                HStack(spacing: 20) {
                    if !baselineScores.isEmpty {
                        HStack(spacing: 5) {
                            RoundedRectangle(cornerRadius: 1)
                                .fill(Color.orange)
                                .frame(width: 18, height: 3)
                            Text("Current")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.white)
                        }
                    }
                    HStack(spacing: 5) {
                        RoundedRectangle(cornerRadius: 1)
                            .fill(Color.white)
                            .frame(width: 18, height: 3)
                        Text("Optimized")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.white)
                    }
                }
            }

            // Chart with Y-axis (matching recommendations section style)
            VStack(alignment: .leading, spacing: 8) {
                // Label
                Text("Energy Evolution")
                    .font(.caption)
                    .fontWeight(.medium)
                    .foregroundColor(.white.opacity(0.8))
                
                // Chart with Y-axis
                HStack(alignment: .top, spacing: 4) {
                    // Y-axis labels (0%, 60%, 120%) - aligned with grid lines for peak performance display
                    VStack(alignment: .trailing, spacing: 0) {
                        // 120% at top (peak performance)
                        Text("120%")
                            .font(.system(size: 7))
                            .foregroundColor(.white.opacity(0.8))
                            .frame(height: 0, alignment: .topTrailing)
                            .padding(.top, 0)

                        Spacer()

                        // 60% in middle
                        Text("60%")
                            .font(.system(size: 7))
                            .foregroundColor(.white.opacity(0.8))
                            .frame(height: 0, alignment: .center)

                        Spacer()

                        // 0% at bottom
                        Text("0%")
                            .font(.system(size: 7))
                            .foregroundColor(.white.opacity(0.8))
                            .frame(height: 0, alignment: .bottomTrailing)
                            .padding(.bottom, 0)
                    }
                    .frame(width: 24, height: 200)
                    
                    // Timeline bar with energy lines
                    VStack(spacing: 0) {
                        GeometryReader { geometry in
                            ZStack(alignment: .leading) {
                                // Energy zone grids (semi-transparent)
                                energyZoneGrids(width: geometry.size.width, height: 200)
                                
                                // Baseline fill area (orange)
                                if !baselineScores.isEmpty {
                                    baselineFillArea(width: geometry.size.width, height: 200)
                                }
                                
                                // Optimal fill area (green/blue)
                                if !optimalScores.isEmpty {
                                    optimalFillArea(width: geometry.size.width, height: 200)
                                }
                                
                                // Baseline energy line (orange, waveform style)
                                if !baselineScores.isEmpty {
                                    baselineEnergyLine(width: geometry.size.width, height: 200)
                                }
                                
                                // Optimal energy line (green/blue, waveform style)
                                if !optimalScores.isEmpty {
                                    optimalEnergyLine(width: geometry.size.width, height: 200)
                                }
                                
                                // ✅ NEW: Rocket symbols for peak performance hours (score > 6.0)
                                if !peakPerformanceHours.isEmpty {
                                    peakPerformanceIndicators(width: geometry.size.width, height: 200)
                                }
                            }
                        }
                        .frame(height: 200)
                        
                        // X-axis labels — positioned to match data x = width * hour / 24
                        GeometryReader { labelGeo in
                            ZStack(alignment: .topLeading) {
                                ForEach([0, 6, 12, 18] as [Int], id: \.self) { hour in
                                    Text(formatHourForXAxis(hour))
                                        .font(.system(size: 8))
                                        .foregroundColor(.white.opacity(0.8))
                                        .fixedSize()
                                        .position(
                                            x: max(12, min(labelGeo.size.width - 12,
                                                           labelGeo.size.width * CGFloat(hour) / 24.0)),
                                            y: 8
                                        )
                                }
                            }
                        }
                        .frame(height: 16)
                        .padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            
            // Insights Section
            if !baselineScores.isEmpty {
                insightsSection
            }
        }
        .padding(16)
        .onAppear {
            // 🐛 DEBUG: Generate comprehensive comparison table when chart appears
            DispatchQueue.main.async {
                generateComprehensiveDebugTable()
            }
        }
    }
    
    // MARK: - Chart Drawing
    
    // Energy zone grids (peak, high, medium, low) - updated for 120% scale
    private func energyZoneGrids(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Low energy zone (0-50%): Red tint
            Rectangle()
                .fill(Color.red.opacity(0.05))
                .frame(width: width, height: height * 0.5)  // 0-60% of 120% scale
                .offset(y: height * 0.5)

            // Medium energy zone (50-80%): Orange tint
            Rectangle()
                .fill(Color.orange.opacity(0.05))
                .frame(width: width, height: height * 0.25)  // 60-90% of 120% scale
                .offset(y: height * 0.25)

            // High energy zone (80-100%): Green tint
            Rectangle()
                .fill(Color.green.opacity(0.05))
                .frame(width: width, height: height * 0.17)  // 90-100% of 120% scale
                .offset(y: height * 0.08)

            // Peak energy zone (100-120%): Purple tint for peak performance
            Rectangle()
                .fill(Color.purple.opacity(0.08))
                .frame(width: width, height: height * 0.17)  // 100-120% of 120% scale

            // Grid lines at zone boundaries
            // 60% line (low/medium boundary) - at 50% of height
            Path { path in
                let y = height * 0.5  // 60% of 120% scale
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Color.gray.opacity(0.15), lineWidth: 1)

            // 100% line (high/peak boundary) - at 17% from top
            Path { path in
                let y = height * 0.17  // 100% of 120% scale
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Color.purple.opacity(0.2), lineWidth: 1)
        }
    }
    
    private func baselineFillArea(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard baselinePercentages.count >= 2 else { return }

            let points = baselinePercentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / 24.0
                // ✅ FIX: Support 120% scale for peak performance display
                let normalizedPercentage = CGFloat(percentage) / 120.0  // Changed from 100.0 to 120.0
                // ✅ FIX: Clamp normalizedPercentage to 0.0-1.0 (120% becomes 1.0)
                let clampedPercentage = max(0.0, min(1.0, normalizedPercentage))
                let y = height - (height * clampedPercentage)
                // ✅ FIX: Clamp y to chart bounds
                let clampedY = max(0, min(height, y))
                return CGPoint(x: x, y: clampedY)
            }
            
            // Draw filled area
            path.move(to: CGPoint(x: 0, y: height))
            for point in points {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: width, y: height))
            path.closeSubpath()
        }
        .fill(Color.orange.opacity(0.2))
    }
    
    private func optimalFillArea(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard optimalPercentages.count >= 2 else { return }

            let points = optimalPercentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / 24.0
                // ✅ FIX: Support 120% scale for peak performance display
                let normalizedPercentage = CGFloat(percentage) / 120.0  // Changed from 100.0 to 120.0
                // ✅ FIX: Clamp normalizedPercentage to 0.0-1.0 (120% becomes 1.0)
                let clampedPercentage = max(0.0, min(1.0, normalizedPercentage))
                let y = height - (height * clampedPercentage)
                // ✅ FIX: Clamp y to chart bounds
                let clampedY = max(0, min(height, y))
                return CGPoint(x: x, y: clampedY)
            }
            
            // Draw filled area
            path.move(to: CGPoint(x: 0, y: height))
            for point in points {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: width, y: height))
            path.closeSubpath()
        }
        .fill(
            Color.white.opacity(0.2)
        )
    }
    
    private func baselineEnergyLine(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard baselinePercentages.count >= 2 else { return }
            
            let points = baselinePercentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / 24.0
                // ✅ FIX: Support 120% scale for peak performance display
                let normalizedPercentage = CGFloat(percentage) / 120.0  // Changed from 100.0 to 120.0
                // ✅ FIX: Clamp normalizedPercentage to 0.0-1.0 (120% becomes 1.0)
                let clampedPercentage = max(0.0, min(1.0, normalizedPercentage))
                let y = height - (height * clampedPercentage)
                // ✅ FIX: Clamp y to chart bounds
                let clampedY = max(0, min(height, y))
                return CGPoint(x: x, y: clampedY)
            }
            
            // Draw smooth curve using Catmull-Rom spline (with height context for clamping)
            drawCatmullRomSpline(path: &path, points: points, segments: 20, chartHeight: height)
        }
        .stroke(Color.orange, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
    }
    
    private func optimalEnergyLine(width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard optimalPercentages.count >= 2 else { return }
            
            let points = optimalPercentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / 24.0
                // ✅ FIX: Support 120% scale for peak performance display
                let normalizedPercentage = CGFloat(percentage) / 120.0  // Changed from 100.0 to 120.0
                // ✅ FIX: Clamp normalizedPercentage to 0.0-1.0 (120% becomes 1.0)
                let clampedPercentage = max(0.0, min(1.0, normalizedPercentage))
                let y = height - (height * clampedPercentage)
                // ✅ FIX: Clamp y to chart bounds
                let clampedY = max(0, min(height, y))

                #if DEBUG
                // Log if percentage conversion shows peak performance
                if percentage > 100 {
                    AppLogger.info("📈 [CHART_DEBUG] Peak performance at hour \(index): \(percentage)% (raw score: \(optimalScores[index]))", category: .energy)
                }
                #endif

                return CGPoint(x: x, y: clampedY)
            }
            
            // Draw smooth curve using Catmull-Rom spline (with height context for clamping)
            drawCatmullRomSpline(path: &path, points: points, segments: 20, chartHeight: height)
        }
        .stroke(
            Color.white,
            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round)
        )
    }
    
    // MARK: - Catmull-Rom Spline Interpolation
    private func drawCatmullRomSpline(path: inout Path, points: [CGPoint], segments: Int, chartHeight: CGFloat) {
        guard points.count >= 2 else { return }
        
        path.move(to: points[0])
        
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i + 2 < points.count ? points[i + 2] : points[i + 1]
            
            for j in 0..<segments {
                let t = CGFloat(j) / CGFloat(segments)
                var point = catmullRomInterpolate(p0: p0, p1: p1, p2: p2, p3: p3, t: t)

                // ✅ FIX: Clamp interpolated y-coordinate to chart bounds (0 to height)
                // This prevents the spline from going above 100% (y < 0) or below 0% (y > height)
                let originalY = point.y
                point.y = max(0, min(chartHeight, point.y))
                
                #if DEBUG
                // Log if interpolation created a point outside bounds
                if originalY < 0 || originalY > chartHeight {
                    AppLogger.warning("📊 [CHART_DEBUG] Interpolated point outside bounds at segment \(j)/\(segments) between hour \(i) and \(i+1): y=\(String(format: "%.2f", originalY)), clamped to \(String(format: "%.2f", point.y)) (bounds: [0, \(chartHeight)])", category: .energy)
                }
                #endif
                
                if j == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }
    
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        let c0 = -0.5 * t3 + t2 - 0.5 * t
        let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
        let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        let c3 = 0.5 * t3 - 0.5 * t2
        
        let x = c0 * p0.x + c1 * p1.x + c2 * p2.x + c3 * p3.x
        let y = c0 * p0.y + c1 * p1.y + c2 * p2.y + c3 * p3.y
        
        return CGPoint(x: x, y: y)
    }
    
    // MARK: - Hour Labels
    // Helper to format hour for x-axis
    private func formatHourForXAxis(_ hour: Int) -> String {
        if hour == 0 {
            return "12 AM"
        } else if hour == 12 {
            return "12 PM"
        } else if hour < 12 {
            return "\(hour) AM"
        } else {
            return "\(hour - 12) PM"
        }
    }
    
    private func formatHourForSuggestion(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour):00 \(period)"
    }
    
    // MARK: - Peak Performance Indicators
    /// Add rocket symbols (🚀) for hours with scores > 6.0 to represent "peak of the peak"
    private func peakPerformanceIndicators(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            ForEach(peakPerformanceHours, id: \.self) { hour in
                let x = width * CGFloat(hour) / 24.0
                let y: CGFloat = 0 // Top of chart (100%)
                
                Text("🚀")
                    .font(.system(size: 12))
                    .offset(x: x - 6, y: y + 4) // Position slightly above the top line
            }
        }
    }
    
    // MARK: - Insights Section
    private var insightsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Total Energy Improvement
            VStack(alignment: .leading, spacing: 8) {
                Text("Your Energy Potential")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.white)
                
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                            .foregroundColor(.white.opacity(0.9))
                            .font(.title3)
                        
                        if totalEnergyImprovement > 0 {
                            Text("You could boost your daily energy by \(totalEnergyImprovement)% with simple habit tweaks")
                                .font(.body)
                                .fontWeight(.medium)
                                .foregroundColor(.white)
                        } else {
                            Text("Your current habits are already close to optimal! Keep up the great work.")
                                .font(.body)
                                .foregroundColor(.white.opacity(0.9))
                        }
                    }
                    
                }
            }
            
            // ✅ REMOVED: Duplicate scenario analysis section - scenarios are now shown in "Top Recommendations" section
        }
        .padding(.top, 8)
    }
    
    // MARK: - Metrics Calculation Helper
    /// Calculate metrics directly from score arrays (same data source as totalEnergyImprovement)
    /// This ensures consistent calculation logic across all onboarding metrics
    static func calculateMetricsFromScores(_ scores: [Double]) -> DailyEnergyMetrics {
        // ✅ VALIDATION: Enhanced input validation
        guard scores.count == 24 else {
            AppLogger.warning("📊 [METRICS_VALIDATION] Invalid scores array length: \(scores.count), expected 24", category: .energy)
            return DailyEnergyMetrics(date: Date(), workEnergy: 0.0, peakHours: 0.0)
        }

        // ✅ VALIDATION: Check for finite values
        guard scores.allSatisfy({ $0.isFinite }) else {
            AppLogger.warning("📊 [METRICS_VALIDATION] Non-finite values found in scores array", category: .energy)
            return DailyEnergyMetrics(date: Date(), workEnergy: 0.0, peakHours: 0.0)
        }
        
        let calendar = Calendar.current
        
        // Get work hours from UserPreferencesManager (from onboarding)
        let workStartTime = UserPreferencesManager.shared.workStartTime
        let workEndTime = UserPreferencesManager.shared.workEndTime
        let workStartHour = calendar.component(.hour, from: workStartTime)
        let workEndHour = calendar.component(.hour, from: workEndTime)
        let hasValidWorkHours = workStartHour != workEndHour
        
        // Calculate Work Energy: Average during work hours
        var workScores: [Double] = []
        if hasValidWorkHours {
            for hour in 0..<24 {
                if isHourDuringWork(hour: hour, workStartHour: workStartHour, workEndHour: workEndHour) {
                    workScores.append(scores[hour])
                }
            }
        }
        
        // If no work hours or no scores in work window, use active hours (6 AM - 10 PM) as fallback
        let workAverage: Double
        if workScores.isEmpty {
            let activeHours = Array(6..<22) // 6 AM to 10 PM
            let activeScores = activeHours.compactMap { hour -> Double? in
                guard hour < scores.count else { return nil }
                let score = scores[hour]
                return score > 0.0 ? score : nil
            }
            workAverage = activeScores.isEmpty ? 0.0 : activeScores.reduce(0, +) / Double(activeScores.count)
        } else {
            workAverage = workScores.reduce(0, +) / Double(workScores.count)
        }
        
        // Calculate Peak Hours: Count hours with energy > 50%
        var peakHours: Double = 0.0
        for score in scores {
            let percentage = (score / 6.0) * 100.0
            if percentage > 50.0 {
                peakHours += 1.0
            }
        }
        
        let metrics = DailyEnergyMetrics(date: Date(), workEnergy: workAverage, peakHours: peakHours)
        
        #if DEBUG
        AppLogger.debug(
            "📊 [FOCUS_METRIC_DEBUG] source=onboarding workEnergy=\(String(format: "%.2f", metrics.workEnergy)) idealWorkEnergy=\(String(format: "%.2f", UserPreferencesManager.shared.idealWorkEnergy)) focusEnergy=\(metrics.workEnergyPercentage)%",
            category: .energy
        )
        #endif
        
        return metrics
    }
    
    // Helper: Check if hour is during work hours
    private static func isHourDuringWork(hour: Int, workStartHour: Int, workEndHour: Int) -> Bool {
        if workStartHour == workEndHour {
            return false
        }
        
        if workStartHour < workEndHour {
            return hour >= workStartHour && hour < workEndHour
        } else {
            return hour >= workStartHour || hour < workEndHour
        }
    }
    
    // MARK: - Health Action Impact Calculation
    /// Compare user's actual habits vs optimal, only showing differences
    private func calculateHealthActionImpacts() -> [HealthActionImpact] {
        guard !baselineScores.isEmpty && !optimalScores.isEmpty else { return [] }
        
        guard let userHabits = onboardingData else {
            // No user habits data - return empty (can't compare)
            return []
        }
        
        let calendar = Calendar.current
        var impacts: [HealthActionImpact] = []
        
        // Determine what user currently does vs what's optimal
        let userMorningCoffeeHour = userHabits.firstCoffeeTime != nil ? 
            calendar.component(.hour, from: userHabits.firstCoffeeTime!) : nil
        let optimalMorningCoffeeHour = (wakeHour + 2) % 24
        let userHasMorningCoffeeAtOptimalTime = userMorningCoffeeHour == optimalMorningCoffeeHour
        // ✅ UPDATED: Check if user has afternoon coffee (numberOfCups > 1 and lastCoffeeTime is in afternoon)
        let userHasAfternoonCoffee = userHabits.numberOfCups > 1 && 
            (userHabits.lastCoffeeTime != nil && calendar.component(.hour, from: userHabits.lastCoffeeTime!) >= 12)
        let optimalHasAfternoonCoffee = true // Optimal includes afternoon coffee
        
        let userHasPostMealMovement = userHabits.postMealMovement
        let optimalHasPostMealMovement = true // Optimal includes post-meal movement
        
        // ✅ UPDATED: Use hasGoodHydrationHabits
        let userHasRegularHydration = userHabits.hasGoodHydrationHabits
        let optimalHasRegularHydration = true // Optimal includes regular hydration
        
        // Check if user exercises regularly (4+ times per week is considered regular)
        let userExercisesRegularly = userHabits.weeklyExerciseFrequency >= 4
        let optimalHasMorningExercise = true
        let optimalHasAfternoonExercise = true
        
        for hour in 0..<24 {
            let baseline = baselinePercentages[hour]
            let optimal = optimalPercentages[hour]
            let improvement = optimal - baseline
            
            if improvement > 10 { // Only show significant improvements (10%+)
                var actions: [String] = []
                
                // 1. Check for morning coffee (if user doesn't have it or has it at wrong time)
                let morningCoffeeHour = optimalMorningCoffeeHour
                if !userHasMorningCoffeeAtOptimalTime {
                    // Coffee effect peaks 30-60min, lasts ~10 hours with decay
                    if hour >= morningCoffeeHour && hour <= (morningCoffeeHour + 3) {
                        if userMorningCoffeeHour == nil {
                            actions.append("Try your first coffee around \(formatHourForSuggestion(morningCoffeeHour)) for better energy timing")
                        } else {
                            actions.append("Moving your coffee to \(formatHourForSuggestion(morningCoffeeHour)) could boost your morning energy")
                        }
                    }
                }
                
                // 2. Check for afternoon coffee (if user doesn't have it)
                let afternoonCoffeeHour = 14
                if !userHasAfternoonCoffee && optimalHasAfternoonCoffee {
                    if hour >= afternoonCoffeeHour && hour <= (afternoonCoffeeHour + 3) {
                        actions.append("Try an afternoon coffee around 2 PM to beat the afternoon slump")
                    }
                }
                
                // 3. Check for post-meal movement (if user doesn't do it)
                if !userHasPostMealMovement && optimalHasPostMealMovement {
                    // ✅ UPDATED: Use separate meal times
                    let mealHours = [
                        calendar.component(.hour, from: userHabits.breakfastTime),
                        calendar.component(.hour, from: userHabits.lunchTime),
                        calendar.component(.hour, from: userHabits.dinnerTime)
                    ]
                    for mealHour in mealHours {
                        // Post-meal movement helps 30min-2h after meal
                        if hour > mealHour && hour <= (mealHour + 2) {
                            actions.append("Take a 10-minute walk after meals to boost energy")
                            break // Only add once per hour
                        }
                    }
                }
                
                // 4. Check for afternoon exercise (if user doesn't exercise regularly)
                let afternoonExerciseHour = 15
                if !userExercisesRegularly && optimalHasAfternoonExercise {
                    // Afternoon exercise boost occurs 2-5 hours after
                    if hour >= (afternoonExerciseHour + 2) && hour <= (afternoonExerciseHour + 5) {
                        actions.append("A 30-minute walk or workout at 3 PM can boost your afternoon energy")
                    }
                }
                
                // 5. Check for hydration (if user doesn't hydrate regularly)
                if !userHasRegularHydration && optimalHasRegularHydration {
                    let hydrationHours = (0..<8).map { (wakeHour + $0 * 2) % 24 }
                    if hydrationHours.contains(hour) {
                        actions.append("Drinking water regularly helps maintain steady energy")
                    }
                }
                
                // 6. Check for morning exercise (if user doesn't exercise regularly)
                let morningExerciseHour = (wakeHour + 1) % 24
                if !userExercisesRegularly && optimalHasMorningExercise {
                    // Morning exercise boost occurs 2-5 hours after
                    if hour >= (morningExerciseHour + 2) && hour <= (morningExerciseHour + 5) {
                        actions.append("Morning movement (even 10 minutes) can boost your day")
                    }
                }
                
                // Only add if there are actual differences to show
                if !actions.isEmpty {
                    impacts.append(HealthActionImpact(
                        hour: hour,
                        improvement: improvement,
                        actions: actions
                    ))
                }
            }
        }
        
        return impacts.sorted { $0.improvement > $1.improvement }
    }
    
    // MARK: - Scenario Generation
    /// Generate fun scenario analyses based on gaps between user historical data vs optimal
    private func generateEnergyScenarios() -> [EnergyScenario] {
        guard !baselineScores.isEmpty && !optimalScores.isEmpty,
              let userHabits = onboardingData else {
            return []
        }
        
        var scenarios: [EnergyScenario] = []
        var scenarioImprovements: [(scenario: EnergyScenario, rawImprovement: Double)] = []
        
        // 1. Sleep Quality Scenario
        if let report = report, report.sleepAnalysis.quality != "excellent" {
            let avgSleepHours = report.sleepAnalysis.averageHours
            let optimalSleepHours = 8.0
            let sleepGap = optimalSleepHours - avgSleepHours
            
            if sleepGap > 0.5 { // Only show if significant gap
                let scenarioScores = calculateScenarioScores(factor: "sleep", userHabits: userHabits)
                let baselineTotal = baselineScores.reduce(0, +)
                let scenarioTotal = scenarioScores.reduce(0, +)
                let rawImprovement = max(0, scenarioTotal - baselineTotal)
                
                let scenario = EnergyScenario(
                    id: "sleep",
                    title: "If you could sleep a bit more each day",
                    icon: "bed.double.fill",
                    iconColor: .blue,
                    description: "Getting \(String(format: "%.1f", optimalSleepHours)) hours of quality sleep instead of \(String(format: "%.1f", avgSleepHours)) hours",
                    scenarioScores: scenarioScores,
                    estimatedImprovement: 0, // Will be set after normalization
                    personifiedTip: "Your body is asking for just a little more rest. Even 30 minutes earlier can make a world of difference in how you feel throughout the day."
                )
                scenarioImprovements.append((scenario, rawImprovement))
            }
        }
        
        // 2. Hydration Scenario
        if !userHabits.hasGoodHydrationHabits {
            let scenarioScores = calculateScenarioScores(factor: "hydration", userHabits: userHabits)
            let baselineTotal = baselineScores.reduce(0, +)
            let scenarioTotal = scenarioScores.reduce(0, +)
            let rawImprovement = max(0, scenarioTotal - baselineTotal)
            
            let scenario = EnergyScenario(
                id: "hydration",
                title: "If you drank water more regularly",
                icon: "drop.fill",
                iconColor: .cyan,
                description: "Staying hydrated throughout your day",
                scenarioScores: scenarioScores,
                estimatedImprovement: 0, // Will be set after normalization
                personifiedTip: "Think of water as your body's gentle energy booster. A glass every 2 hours keeps your energy steady, like a friend reminding you to take care of yourself."
            )
            scenarioImprovements.append((scenario, rawImprovement))
        }
        
        // 3. Exercise Scenario
        if userHabits.weeklyExerciseFrequency < 4 {
            let currentFreq = userHabits.weeklyExerciseFrequency
            let optimalFreq = 5
            let scenarioScores = calculateScenarioScores(factor: "exercise", userHabits: userHabits)
            let baselineTotal = baselineScores.reduce(0, +)
            let scenarioTotal = scenarioScores.reduce(0, +)
            let rawImprovement = max(0, scenarioTotal - baselineTotal)
            
            let scenario = EnergyScenario(
                id: "exercise",
                title: "If you moved your body more often",
                icon: "figure.run",
                iconColor: .green,
                description: "Increasing from \(currentFreq) to \(optimalFreq) workouts per week",
                scenarioScores: scenarioScores,
                estimatedImprovement: 0, // Will be set after normalization
                personifiedTip: "Your body loves to move! Even a 20-minute walk after lunch can wake up your energy. It's like giving yourself a natural energy drink, but better."
            )
            scenarioImprovements.append((scenario, rawImprovement))
        }
        
        // 4. Combined Meal Quality + Post-Meal Movement Scenario
        if userHabits.mealQuality < 5 || !userHabits.postMealMovement {
            let scenarioScores = calculateScenarioScores(factor: "mealQualityAndMovement", userHabits: userHabits)
            let baselineTotal = baselineScores.reduce(0, +)
            let scenarioTotal = scenarioScores.reduce(0, +)
            let rawImprovement = max(0, scenarioTotal - baselineTotal)
            
            let qualityDescription: String
            switch userHabits.mealQuality {
            case 1: qualityDescription = "ultra-processed"
            case 2: qualityDescription = "processed"
            case 3: qualityDescription = "minimally processed"
            case 4: qualityDescription = "whole foods"
            default: qualityDescription = "current"
            }
            
            var descriptionParts: [String] = []
            if userHabits.mealQuality < 5 {
                descriptionParts.append("upgrading from \(qualityDescription) to nutrient-dense whole foods")
            }
            if !userHabits.postMealMovement {
                descriptionParts.append("taking a 15-minute walk after meals")
            }
            let combinedDescription = descriptionParts.joined(separator: " and ")
            
            let scenario = EnergyScenario(
                id: "mealQualityAndMovement",
                title: "If you improved your meals and movement",
                icon: "leaf.fill",
                iconColor: .green,
                description: combinedDescription.isEmpty ? "Better meal quality and post-meal movement" : combinedDescription,
                scenarioScores: scenarioScores,
                estimatedImprovement: 0, // Will be set after normalization
                personifiedTip: "Think of your meals as fuel for your energy engine. Nutrient-dense foods are like premium fuel, and a gentle walk after eating helps your body process that fuel more efficiently - giving you steady, long-lasting energy instead of quick spikes and crashes."
            )
            scenarioImprovements.append((scenario, rawImprovement))
        }
        
        // 5. Coffee Timing Scenario (only if user drinks coffee but at wrong time)
        if let firstCoffee = userHabits.firstCoffeeTime {
            let calendar = Calendar.current
            let userCoffeeHour = calendar.component(.hour, from: firstCoffee)
            let optimalCoffeeHour = (wakeHour + 2) % 24
            let hourDiff = abs(userCoffeeHour - optimalCoffeeHour)
            
            if hourDiff > 1 { // More than 1 hour difference
                let scenarioScores = calculateScenarioScores(factor: "coffeeTiming", userHabits: userHabits)
                let baselineTotal = baselineScores.reduce(0, +)
                let scenarioTotal = scenarioScores.reduce(0, +)
                let rawImprovement = max(0, scenarioTotal - baselineTotal)
                
                let scenario = EnergyScenario(
                    id: "coffeeTiming",
                    title: "If you timed your coffee just right",
                    icon: "cup.and.saucer.fill",
                    iconColor: .brown,
                    description: "Having your first coffee around \(formatHourForSuggestion(optimalCoffeeHour))",
                    scenarioScores: scenarioScores,
                    estimatedImprovement: 0, // Will be set after normalization
                    personifiedTip: "Your morning coffee is like a friend who knows exactly when you need them most. Waiting 2 hours after waking lets your natural energy wake up first, then coffee gives you that perfect boost."
                )
                scenarioImprovements.append((scenario, rawImprovement))
            }
        }
        
        // 6. Light Exposure Scenario (only if current light exposure is suboptimal)
        if let report = report {
            let currentMorningMinutes = report.lightExposureAnalysis.averageMorningMinutes
            let optimalMorningMinutes = 30.0 // Target: 30 minutes
            
            if currentMorningMinutes < 20.0 { // Show if below good threshold
                let scenarioScores = calculateScenarioScores(factor: "lightExposure", userHabits: userHabits)
                let baselineTotal = baselineScores.reduce(0, +)
                let scenarioTotal = scenarioScores.reduce(0, +)
                let rawImprovement = max(0, scenarioTotal - baselineTotal)
                
                let scenario = EnergyScenario(
                    id: "lightExposure",
                    title: "If you got more morning sunlight",
                    icon: "sun.max.fill",
                    iconColor: .yellow,
                    description: "Getting 30 minutes of natural light within an hour of waking",
                    scenarioScores: scenarioScores,
                    estimatedImprovement: 0, // Will be set after normalization
                    personifiedTip: "Your body's internal clock loves the morning sun. Just 30 minutes outside after waking is like pressing the reset button on your energy - it tells your body 'it's time to be awake and alert!'"
                )
                scenarioImprovements.append((scenario, rawImprovement))
            }
        }
        
        // ✅ FIX: Normalize contributions so they represent correct proportions
        // Calculate total improvement from baseline to optimal
        let baselineTotal = baselineScores.reduce(0, +)
        let optimalTotal = optimalScores.reduce(0, +)
        let totalOptimalImprovement = max(0.1, optimalTotal - baselineTotal)
        
        // Calculate total of all scenario improvements (may exceed optimal due to overlap)
        let totalScenarioImprovement = scenarioImprovements.reduce(0.0) { $0 + $1.rawImprovement }
        
        // Normalize each scenario's contribution
        // ✅ FIX: Calculate each scenario's contribution as a percentage of baseline improvement
        // This ensures contributions are independent and don't sum to > 100% incorrectly
        for (scenario, rawImprovement) in scenarioImprovements {
            let normalizedContribution: Int
            if baselineTotal > 0.1 {
                // Calculate as percentage improvement from baseline
                // This shows how much this scenario improves energy relative to baseline
                normalizedContribution = Int(round((rawImprovement / baselineTotal) * 100.0))
            } else {
                normalizedContribution = 0
            }
            
            // Create new scenario with normalized contribution
            let updatedScenario = EnergyScenario(
                id: scenario.id,
                title: scenario.title,
                icon: scenario.icon,
                iconColor: scenario.iconColor,
                description: scenario.description,
                scenarioScores: scenario.scenarioScores,
                estimatedImprovement: normalizedContribution,
                personifiedTip: scenario.personifiedTip
            )
            scenarios.append(updatedScenario)
        }
        
        
        return scenarios.sorted { $0.estimatedImprovement > $1.estimatedImprovement }
    }
    
    /// Calculate energy scores for a specific scenario using the actual energy scoring engine
    /// ✅ Made internal so it can be accessed from OnboardingCompletionView
    func calculateScenarioScores(factor: String, userHabits: OnboardingHealthData) -> [Double] {
        guard let report = report else { return baselineScores }

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())

        // 🐛 DEBUG: Log scenario calculation start (only if verbose logging enabled)
        #if DEBUG
        if EnergyLogConfig.shared.logScenarioDetails {
            AppLogger.info("🐛 [SCENARIO_DEBUG] ═══════════════════════════════════════", category: .energy)
            AppLogger.info("🐛 [SCENARIO_DEBUG] SCENARIO CALCULATION - \(factor.uppercased())", category: .energy)
            AppLogger.info("🐛 [SCENARIO_DEBUG] ═══════════════════════════════════════", category: .energy)
        }
        #endif

        // Get energy scoring engine
        let energyScoringEngine = EnergyScoringEngineManager.shared.getSharedEngine(
            energyProfileManager: EnergyDataManager.shared,
            healthKitManager: HealthKitManager.shared
        )

        // ✅ CRITICAL FIX: Set median sleep BEFORE generating baseline data
        // This ensures baseline analysis uses median sleep (7-day average) instead of last night's sleep
        let healthKitManager = HealthKitManager.shared
        
        // Always use median sleep from report for baseline analysis (not last night's sleep)
        let medianSleepHours = report.sleepAnalysis.averageHours // 7-day median
        let targetSleep = AppConstants.Sleep.targetHours // 8 hours in seconds
        let medianSleepSeconds = medianSleepHours * 3600
        let medianSleepDebt = max(0, (targetSleep / 3600.0) - medianSleepHours) // ✅ FIX: Convert targetSleep to hours
        
        // Determine sleep values for this scenario
        let scenarioSleepSeconds: TimeInterval
        let scenarioSleepDebt: TimeInterval
        
        if factor == "sleep" {
            // Sleep scenario: Use perfect 8h sleep with 0 debt
            scenarioSleepSeconds = targetSleep
            scenarioSleepDebt = 0
            
            #if DEBUG
            if EnergyLogConfig.shared.logScenarioDetails {
                AppLogger.info("🐛 [SLEEP_DEBUG] ═══════════════════════════════════════", category: .energy)
                AppLogger.info("🐛 [SLEEP_DEBUG] SLEEP SCENARIO - Optimizing from median (\(medianSleepHours)h) to perfect (\(targetSleep/3600)h)", category: .energy)
                AppLogger.info("🐛 [SLEEP_DEBUG] • Setting sleep: \(targetSleep/3600)h, sleep debt: 0h", category: .energy)
                AppLogger.info("🐛 [SLEEP_DEBUG] ═══════════════════════════════════════", category: .energy)
            }
            #endif
        } else {
            // All other scenarios: Use median sleep
            scenarioSleepSeconds = medianSleepSeconds
            scenarioSleepDebt = medianSleepDebt
            
            #if DEBUG
            if EnergyLogConfig.shared.logScenarioDetails {
                AppLogger.info("🐛 [SCENARIO_BASELINE] ═════ SETTING MEDIAN SLEEP FOR BASELINE ═════", category: .energy)
                AppLogger.info("🐛 [SCENARIO_BASELINE] • Using report.sleepAnalysis.averageHours (MEDIAN): \(medianSleepHours)h", category: .energy)
                AppLogger.info("🐛 [SCENARIO_BASELINE] • Calculated sleep debt: \(medianSleepDebt)h (target: \(targetSleep/3600)h)", category: .energy)
                AppLogger.info("🐛 [SCENARIO_BASELINE] ═══════════════════════════════════════", category: .energy)
            }
            #endif
        }

        // ✅ FIX: Use withTemporarySleepValues to avoid "Publishing changes from within view updates" error
        // This method temporarily sets values, executes the calculation, then restores original values
        return healthKitManager.withTemporarySleepValues(
            lastNightSleep: scenarioSleepSeconds,
            sleepDebt: scenarioSleepDebt
        ) {
            // Generate baseline temporary data from user's actual habits (same as baseline generation)
            let baselineTemporaryData = generateBaselineTemporaryData(
                from: userHabits,
                report: report,
                date: today
            )

            // Create scenario-specific temporary data by modifying baseline data
            let scenarioTemporaryData = createScenarioTemporaryData(
                factor: factor,
                baselineData: baselineTemporaryData,
                userHabits: userHabits,
                report: report,
                date: today
            )

            // 🐛 DEBUG: Log health actions input data for this scenario (only if verbose logging enabled)
            #if DEBUG
            if EnergyLogConfig.shared.logScenarioDetails {
                AppLogger.info("🐛 [SCENARIO_DEBUG] Scenario Health Actions Input Data:", category: .energy)
                
                // ✅ FIX: Log sleep data that will be used
                AppLogger.info("🐛 [SCENARIO_DEBUG] • Sleep: \(String(format: "%.1f", scenarioSleepSeconds/3600))h, Sleep Debt: \(String(format: "%.1f", scenarioSleepDebt/3600))h", category: .energy)
                
                if let scenarioData = scenarioTemporaryData {
                    AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Meals: \(scenarioData.meals?.count ?? 0)", category: .energy)
                    if let meals = scenarioData.meals {
                        for (index, meal) in meals.enumerated() {
                            let hour = Calendar.current.component(.hour, from: meal.timestamp)
                            AppLogger.info("🐛 [SCENARIO_DEBUG]   - Meal \(index+1): \(hour):00, Quality: \(meal.mealQuality), Size: \(meal.estimatedSize), Movement: \(meal.postMealMovement)", category: .energy)
                        }
                    }
                    AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Coffee: \(scenarioData.coffeeLogs?.count ?? 0)", category: .energy)
                    if let coffees = scenarioData.coffeeLogs {
                        for (index, coffee) in coffees.enumerated() {
                            let hour = Calendar.current.component(.hour, from: coffee.timestamp)
                            AppLogger.info("🐛 [SCENARIO_DEBUG]   - Coffee \(index+1): \(hour):00", category: .energy)
                        }
                    }
                    let hydrationTotal = scenarioData.hydrationLogs?.reduce(0) { $0 + $1.amount } ?? 0
                    AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Hydration: \(scenarioData.hydrationLogs?.count ?? 0) logs, Total: \(hydrationTotal)ml", category: .energy)
                    AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Exercise: \(scenarioData.exerciseSessions?.count ?? 0) sessions", category: .energy)
                    // ✅ NEW: Log focus blocks
                    AppLogger.info("🐛 [SCENARIO_DEBUG] • Total Focus Blocks: \(scenarioData.focusBlocks?.count ?? 0) blocks", category: .energy)
                    if let focusBlocks = scenarioData.focusBlocks {
                        for (index, block) in focusBlocks.enumerated() {
                            let startHour = calendar.component(.hour, from: block.startTime)
                            let endHour = calendar.component(.hour, from: block.endTime)
                            let duration = Int(block.duration / 60)
                            AppLogger.info("🐛 [SCENARIO_DEBUG]   - Block \(index+1): \(startHour):00-\(endHour):00 (\(duration)min), Type: \(block.type.rawValue)", category: .energy)
                        }
                    }
                    // ✅ NEW: Log light exposure
                    if let lightExposure = scenarioData.lightExposure {
                        AppLogger.info("🐛 [SCENARIO_DEBUG] • Morning Light: \(lightExposure.morningLightMinutes)min, Natural Light: \(lightExposure.naturalLightHours)h", category: .energy)
                    }
                } else {
                    AppLogger.info("🐛 [SCENARIO_DEBUG] • Using HealthKit data (no temporary data injection)", category: .energy)
                }
            }
            #endif
            
            var scenarioScores: [Double] = []

            #if DEBUG
            if EnergyLogConfig.shared.logScenarioDetails {
                AppLogger.info("🐛 [SCENARIO_DEBUG] Starting 24-hour scenario calculation...", category: .energy)
            }
            #endif

            // Calculate scores for all 24 hours using the energy scoring engine
            for hour in 0..<24 {
                guard let hourDate = calendar.date(bySettingHour: hour, minute: 0, second: 0, of: today) else {
                    scenarioScores.append(baselineScores[hour])
                    continue
                }

                // Create context with scenario-specific temporary data
                let context = EnergyCalculationContext.historical(
                    at: hourDate,
                    temporaryData: scenarioTemporaryData
                )

                // Calculate energy score using the scientific method
                let result = energyScoringEngine.calculateEnergyScoreWithModifiers(context: context)
                scenarioScores.append(result.score)

                // 🐛 DEBUG: Log energy score for this hour (only if verbose logging enabled)
                #if DEBUG
                if EnergyLogConfig.shared.logPerHourDetails {
                    AppLogger.info("🐛 [SCENARIO_DEBUG] Hour \(String(format: "%02d", hour)):00 → Energy Score: \(String(format: "%.2f", result.score))", category: .energy)
                }
                #endif
            }

            // 🐛 DEBUG: Log complete scenario curve and comparison (summary always logged, details conditional)
            #if DEBUG
            let baselineAvg = baselineScores.reduce(0, +) / Double(baselineScores.count)
            let scenarioAvg = scenarioScores.reduce(0, +) / Double(scenarioScores.count)
            let avgImprovement = scenarioAvg - baselineAvg
            
            // Always log summary (one line per scenario)
            AppLogger.info("📊 [SCENARIO] \(factor.uppercased()): avg=\(String(format: "%.2f", scenarioAvg)), improvement=\(String(format: "+%.1f", avgImprovement)) pts", category: .energy)
            
            if EnergyLogConfig.shared.logScenarioDetails {
                AppLogger.info("🐛 [SCENARIO_DEBUG] ═══════════════════════════════════════", category: .energy)
                AppLogger.info("🐛 [SCENARIO_DEBUG] \(factor.uppercased()) SCENARIO - Complete 24-Hour Profile (Raw Scores):", category: .energy)
                let scenarioScoreString = scenarioScores.map { String(format: "%.1f", $0) }.joined(separator: ", ")
                AppLogger.info("🐛 [SCENARIO_DEBUG] [Hours 00-23]: [\(scenarioScoreString)]", category: .energy)
                AppLogger.info("🐛 [SCENARIO_DEBUG] Average Energy Improvement: \(String(format: "%.1f", avgImprovement)) raw score points (Base: \(String(format: "%.2f", baselineAvg)), Scenario: \(String(format: "%.2f", scenarioAvg)))", category: .energy)
                AppLogger.info("🐛 [SCENARIO_DEBUG] ═══════════════════════════════════════", category: .energy)
            }
            #endif

            return scenarioScores
        }
    }

    /// 🐛 DEBUG: Generate comprehensive debug table comparing all energy curves
    /// Only generates detailed table if verbose logging is enabled
    private func generateComprehensiveDebugTable() {
        #if DEBUG
        // Skip detailed table generation if verbose logging is disabled
        guard EnergyLogConfig.shared.logScenarioDetails else {
            // Just log a brief summary
            let baselineAvg = baselineScores.reduce(0, +) / Double(max(1, baselineScores.count))
            let optimalAvg = optimalScores.reduce(0, +) / Double(max(1, optimalScores.count))
            let improvement = baselineAvg > 0 ? ((optimalAvg - baselineAvg) / baselineAvg) * 100.0 : 0.0
            AppLogger.info("📊 [ENERGY_SUMMARY] Baseline avg: \(String(format: "%.2f", baselineAvg)), Optimal avg: \(String(format: "%.2f", optimalAvg)), Improvement: \(String(format: "+%.1f%%", improvement))", category: .energy)
            return
        }
        
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] COMPLETE ENERGY CURVES COMPARISON TABLE", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] ═══════════════════════════════════════", category: .energy)

        let scenarios = generateEnergyScenarios()
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] Generated \(scenarios.count) scenarios for comparison", category: .energy)

        // Create header
        var headerLine = "Hour | Baseline | Optimal"
        // ✅ Add optimized schedule column if available
        if let optimizedScores = metricsScores, !optimizedScores.isEmpty {
            headerLine += " | Optimized"
        }
        for scenario in scenarios.prefix(4) { // Limit to first 4 scenarios for readability
            headerLine += " | \(scenario.id.prefix(8))"
        }
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] \(headerLine)", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] " + String(repeating: "-", count: headerLine.count), category: .energy)

        // Generate table rows for each hour
        for hour in 0..<24 {
            let baselineScore = baselineScores.indices.contains(hour) ? baselineScores[hour] : 0.0
            let optimalScore = optimalScores.indices.contains(hour) ? optimalScores[hour] : 0.0

            var rowLine = String(format: " %02d  | %6.2f | %6.2f", hour, baselineScore, optimalScore)
            
            // ✅ Add optimized schedule score if available
            if let optimizedScores = metricsScores, optimizedScores.indices.contains(hour) {
                rowLine += String(format: " | %8.2f", optimizedScores[hour])
            }

            // Add scenario scores
            for scenario in scenarios.prefix(4) {
                let scenarioScore = scenario.scenarioScores.indices.contains(hour) ? scenario.scenarioScores[hour] : 0.0
                rowLine += String(format: " | %8.2f", scenarioScore)
            }
            AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] \(rowLine)", category: .energy)
        }

        // Add summary statistics
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] " + String(repeating: "-", count: headerLine.count), category: .energy)
        let baselineAvg = baselineScores.reduce(0, +) / Double(baselineScores.count)
        let optimalAvg = optimalScores.reduce(0, +) / Double(optimalScores.count)
        let optimalImprovement = baselineAvg > 0 ? ((optimalAvg - baselineAvg) / baselineAvg) * 100.0 : 0.0

        var avgLine = String(format: "Avg  | %6.2f | %6.2f", baselineAvg, optimalAvg)
        // ✅ Add optimized schedule average if available
        if let optimizedScores = metricsScores, !optimizedScores.isEmpty {
            let optimizedAvg = optimizedScores.reduce(0, +) / Double(optimizedScores.count)
            avgLine += String(format: " | %8.2f", optimizedAvg)
        }
        for scenario in scenarios.prefix(4) {
            let scenarioAvg = scenario.scenarioScores.reduce(0, +) / Double(scenario.scenarioScores.count)
            avgLine += String(format: " | %8.2f", scenarioAvg)
        }
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] \(avgLine)", category: .energy)

        var impLine = String(format: "Imp%% | %6@ | %6.1f", "---", optimalImprovement)
        // ✅ Add optimized schedule improvement if available
        if let optimizedScores = metricsScores, !optimizedScores.isEmpty {
            let optimizedAvg = optimizedScores.reduce(0, +) / Double(optimizedScores.count)
            let optimizedImprovement = baselineAvg > 0 ? ((optimizedAvg - baselineAvg) / baselineAvg) * 100.0 : 0.0
            impLine += String(format: " | %8.1f", optimizedImprovement)
        }
        for scenario in scenarios.prefix(4) {
            let scenarioAvg = scenario.scenarioScores.reduce(0, +) / Double(scenario.scenarioScores.count)
            let scenarioImprovement = baselineAvg > 0 ? ((scenarioAvg - baselineAvg) / baselineAvg) * 100.0 : 0.0
            impLine += String(format: " | %8.1f", scenarioImprovement)
        }
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] \(impLine)", category: .energy)

        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] ═══════════════════════════════════════", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] Energy scores are on 0.5-6.0 scale (Raw)", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] Improvement percentages calculated as: ((avg - baseline) / baseline) * 100", category: .energy)
        AppLogger.info("🐛 [COMPREHENSIVE_DEBUG] ═══════════════════════════════════════", category: .energy)
        #endif
    }

    /// Generate baseline temporary health data from user habits (same logic as OnboardingBaselineEnergyGenerator)
    /// ✅ FIX: Always generate baseline data for scenarios to ensure proper inheritance
    /// Scenarios need baseline data + optimization, not just optimization alone
    private func generateBaselineTemporaryData(
        from userHabits: OnboardingHealthData,
        report: OnboardingHealthReport,
        date: Date
    ) -> TemporaryHealthData? {
        // ✅ FIX: Use the exact same data generator methods as actual baseline generation
        // This ensures 100% consistency between baseline and scenario calculations
        #if DEBUG
        if EnergyLogConfig.shared.logScenarioDetails {
            AppLogger.info("🐛 [SCENARIO_BASELINE] Generating baseline data for scenario calculations", category: .energy)
        }
        #endif
        
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let dataGenerator = OnboardingHealthDataGenerator.shared
        
        // ✅ Use same methods as OnboardingBaselineEnergyGenerator.generateBaselineEnergyProfileTCM()
        // Generate meals using separate meal times
        let meals = dataGenerator.generateMealsUpToHour(23, date: today, from: userHabits)
        
        // Generate coffee logs using numberOfCups and first/last times
        let coffeeLogs = dataGenerator.generateCoffeeLogsUpToHour(23, date: today, from: userHabits)
        
        // Generate hydration logs using hasGoodHydrationHabits
        let hydrationLogs = dataGenerator.generateHydrationLogsUpToHour(23, date: today, from: userHabits)
        
        // ✅ FIX: Remove exercise and focus blocks from scenario baseline (same as actual baseline generator)
        // Scenarios should only show the impact of individual health habits, not optimized schedules
        // Exercise and focus blocks are part of the optimized schedule, not individual health habit scenarios
        
        // ✅ Note: Baseline sets lightExposure to nil (handled by TCM base)
        // Sleep is handled via HealthKitManager.sleepDebt (not in temporary data)
        
        return TemporaryHealthData(
            meals: meals.isEmpty ? nil : meals,
            coffeeLogs: coffeeLogs.isEmpty ? nil : coffeeLogs,
            hydrationLogs: hydrationLogs.isEmpty ? nil : hydrationLogs,
            exerciseSessions: nil,  // ✅ FIX: No exercise in scenarios (optimized schedule provides it)
            lightExposure: nil, // Same as baseline - handled by TCM base
            focusBlocks: nil  // ✅ FIX: No focus blocks in scenarios (optimized schedule provides it)
        )
    }
    
    /// Create scenario-specific temporary health data by modifying baseline data
    private func createScenarioTemporaryData(
        factor: String,
        baselineData: TemporaryHealthData?,
        userHabits: OnboardingHealthData,
        report: OnboardingHealthReport,
        date: Date
    ) -> TemporaryHealthData? {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: date)
        let wakeHour = self.wakeHour
        
        // Start with baseline data
        var meals = baselineData?.meals ?? []
        var coffeeLogs = baselineData?.coffeeLogs ?? []
        var hydrationLogs = baselineData?.hydrationLogs ?? []
        var exerciseSessions: [ExerciseSession] = []  // ✅ FIX: Scenarios should not inherit exercise
        var lightExposure = baselineData?.lightExposure
        // ✅ FIX: Scenarios should never have focus blocks (they're part of optimized schedule, not individual habits)
        
        switch factor {
        case "sleep":
            // ✅ Sleep is handled via HealthKitManager.sleepDebt (set to 0 in calculateScenarioScores)
            // Keep baseline data as-is
            break
            
        case "hydration":
            // ✅ Match optimal profile: 2000ml (8 glasses, 250ml each)
            let totalML = 2000 // Optimal hydration (8 glasses)
            let targetLogs = 8
            let mlPerLog = 250 // ✅ Match optimal: 250ml per glass
            hydrationLogs = (0..<targetLogs).compactMap { i in
                let logHour = (wakeHour + (i * 2)) % 24
                guard let logDate = calendar.date(bySettingHour: logHour, minute: 0, second: 0, of: today) else {
                    return nil
                }
                return HydrationLog(
                    id: UUID(),
                    timestamp: logDate,
                    amount: mlPerLog,
                    duringFocusBlock: false,
                    blockId: nil
                )
            }
            
        case "exercise":
            // ✅ Match optimal profile: Morning (wakeHour + 1, 30min moderate) + Afternoon (15:00, 30min moderate)
            exerciseSessions = []
            
            // Morning exercise: 1 hour after wake (circadian boost)
            if let morningExerciseDate = calendar.date(bySettingHour: (wakeHour + 1) % 24, minute: 0, second: 0, of: today) {
                exerciseSessions.append(ExerciseSession(
                    id: UUID(),
                    startDate: morningExerciseDate,
                    duration: 30 * 60, // 30 minutes
                    intensity: .moderate,
                    averageHeartRate: nil,
                    activityType: "Running",
                    source: .manual,
                    healthKitWorkoutId: nil
                ))
            }
            
            // Afternoon exercise: 3 PM (combats afternoon dip)
            if let afternoonExerciseDate = calendar.date(bySettingHour: 15, minute: 0, second: 0, of: today) {
                exerciseSessions.append(ExerciseSession(
                    id: UUID(),
                    startDate: afternoonExerciseDate,
                    duration: 30 * 60, // 30 minutes
                    intensity: .moderate,
                    averageHeartRate: nil,
                    activityType: "Running",
                    source: .manual,
                    healthKitWorkoutId: nil
                ))
            }
            
        case "coffeeTiming":
            // ✅ Match optimal profile: 2 cups (wakeHour + 2, and 14:00)
            let optimalCoffeeHour = (wakeHour + 2) % 24
            coffeeLogs = []
            
            if let optimalCoffeeDate = calendar.date(bySettingHour: optimalCoffeeHour, minute: 0, second: 0, of: today) {
                coffeeLogs.append(CoffeeLog(
                    id: UUID(),
                    timestamp: optimalCoffeeDate,
                    duringFocusBlock: false,
                    blockId: nil
                ))
            }
            
            // Add afternoon coffee (14:00)
            if let afternoonCoffeeDate = calendar.date(bySettingHour: 14, minute: 0, second: 0, of: today) {
                coffeeLogs.append(CoffeeLog(
                    id: UUID(),
                    timestamp: afternoonCoffeeDate,
                    duringFocusBlock: false,
                    blockId: nil
                ))
            }
            
        case "lightExposure":
            // ✅ Match optimal profile: 30min natural, 2.0h natural light, eveningScreenTime: 0
            let wakeTime = UserPreferencesManager.shared.wakeTime
            let morningLightTime = calendar.date(bySettingHour: wakeHour, minute: 15, second: 0, of: today) ?? wakeTime
            
            lightExposure = LightExposure(
                morningLightMinutes: 30, // ✅ Match optimal
                morningLightIntensity: .natural, // ✅ Match optimal
                morningLightTimestamp: morningLightTime,
                eveningLightCutoff: calendar.date(bySettingHour: (wakeHour + 14) % 24, minute: 0, second: 0, of: today), // ✅ Match optimal: 2 hours before bedtime
                eveningScreenTime: 0, // ✅ Match optimal: no evening screen time
                naturalLightHours: 2.0, // ✅ Match optimal
                artificialBrightLightMinutes: 0,
                dataSource: .inferred,
                confidence: 0.9,
                calculatedAt: Date()
            )
            
        case "mealQuality", "mealQualityAndMovement":
            // ✅ Match optimal profile: quality 5 (nutrient-dense) + post-meal movement: true, movementMinutes: 15
            meals = meals.map { meal in
                EnhancedMealEntry(
                    id: meal.id,
                    timestamp: meal.timestamp,
                    mealQuality: 5, // ✅ Match optimal: nutrient-dense
                    estimatedSize: meal.estimatedSize,
                    postMealMovement: true, // ✅ Match optimal: also enable post-meal movement
                    movementMinutes: 15, // ✅ Match optimal
                    qualityInputMethod: meal.qualityInputMethod,
                    photoURL: meal.photoURL
                )
            }
            
        default:
            break
        }
        
        return TemporaryHealthData(
            meals: meals.isEmpty ? nil : meals,
            coffeeLogs: coffeeLogs.isEmpty ? nil : coffeeLogs,
            hydrationLogs: hydrationLogs.isEmpty ? nil : hydrationLogs,
            exerciseSessions: exerciseSessions.isEmpty ? nil : exerciseSessions,
            lightExposure: lightExposure,
            focusBlocks: nil  // ✅ FIX: Scenarios should never have focus blocks (optimized schedule provides them)
        )
    }
    
    /// Calculate scenario improvement as contribution to total optimal improvement
    /// ✅ FIX: Show individual scenarios as contributions to total, not standalone percentages
    /// This makes it intuitive: each change contributes X% of the total 23% improvement
    private func calculateAverageImprovement(baseline: [Double], scenario: [Double]) -> Int {
        guard baseline.count == scenario.count else { return 0 }
        
        // Calculate total energy capacity (area under curve)
        let baselineTotal = baseline.reduce(0, +)
        let scenarioTotal = scenario.reduce(0, +)
        let optimalTotal = optimalScores.reduce(0, +)
        
        // Total improvement from baseline to optimal
        let totalImprovement = optimalTotal - baselineTotal
        
        // This scenario's improvement from baseline
        let scenarioImprovement = scenarioTotal - baselineTotal
        
        // Calculate what percentage of the total improvement this scenario contributes
        if totalImprovement > 0.1 {
            let contributionPercent = (scenarioImprovement / totalImprovement) * 100.0
            return Int(round(contributionPercent))
        } else if baselineTotal > 0.1 {
            // Fallback: if no optimal data, use standalone percentage
            let percentageBoost = ((scenarioTotal - baselineTotal) / baselineTotal) * 100.0
            return Int(round(percentageBoost))
        } else {
            // Final fallback: use absolute improvement
            let absoluteImprovement = ((scenarioTotal - baselineTotal) / (6.0 * 24.0)) * 100.0
            return Int(round(absoluteImprovement))
        }
    }
}

// MARK: - Supporting Types
struct HealthActionImpact {
    let hour: Int
    let improvement: Int
    let actions: [String]
}

struct HealthActionImpactRow: View {
    let impact: HealthActionImpact
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "clock.fill")
                    .foregroundColor(.blue)
                    .font(.caption)
                
                Text("Around \(formatHour(impact.hour))")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
                
                Spacer()
                
                Text("+\(impact.improvement)% energy")
                    .font(.subheadline)
                    .fontWeight(.semibold)
                    .foregroundColor(.green)
            }
            
            ForEach(impact.actions, id: \.self) { action in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "lightbulb.fill")
                        .foregroundColor(.orange)
                        .font(.caption)
                        .padding(.top, 2)
                    
                    Text(action)
                        .font(.body)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.leading, 4)
            }
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 12)
        .background(Color(.systemGray6))
        .cornerRadius(12)
    }
    
    private func formatHour(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour):00 \(period)"
    }
}

// MARK: - Supporting Types for Scenarios
struct EnergyScenario: Identifiable {
    let id: String
    let title: String
    let icon: String
    let iconColor: Color
    let description: String
    let scenarioScores: [Double] // Energy profile for this scenario
    let estimatedImprovement: Int // Average percentage improvement
    let personifiedTip: String // Warm, personified tip
}

struct EnergyScenarioCard: View {
    let scenario: EnergyScenario
    let baselineScores: [Double]
    let wakeHour: Int
    
    // Convert scores to percentages using box approach mapping
    private var baselinePercentages: [Int] {
        baselineScores.map { scoreToPercentage($0) }
    }

    private var scenarioPercentages: [Int] {
        scenario.scenarioScores.map { scoreToPercentage($0) }
    }

    // Onboarding mini-card anchor:
    // Use personalized S_GOLD for consistency across onboarding recommendation cards.
    private var onboardingCardAnchor: Double {
        let sGold = UserPreferencesManager.shared.idealWorkEnergy
        if sGold.isFinite && sGold > 0.5 {
            return min(AppConstants.EnergyScoring.theoreticalMaxScore, sGold)
        }
        return AppConstants.EnergyScoring.chartNormalizationAnchor
    }

    // Map raw score with onboarding-specific anchor (kept local to onboarding UI).
    private func scoreToPercentage(_ score: Double) -> Int {
        guard score.isFinite else { return 0 }
        let percentage = (score / onboardingCardAnchor) * 100.0
        return Int(round(min(AppConstants.EnergyScoring.chartMaxPercentage, max(0.0, percentage))))
    }
    
    // Helper to format hour for display
    private func formatHourForDisplay(_ hour: Int) -> String {
        let period = hour >= 12 ? "PM" : "AM"
        let displayHour = hour == 0 ? 12 : (hour > 12 ? hour - 12 : hour)
        return "\(displayHour):00 \(period)"
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            // Header
            HStack(spacing: 12) {
                Image(systemName: scenario.icon)
                    .foregroundColor(scenario.iconColor)
                    .font(.title2)
                    .frame(width: 40, height: 40)
                    .background(
                        Circle()
                            .fill(scenario.iconColor.opacity(0.15))
                    )
                
                VStack(alignment: .leading, spacing: 4) {
                    Text(scenario.title)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    
                    Text(scenario.description)
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                
                Spacer()
            }
            
            // Mini Energy Profile Chart (matching main chart style)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Energy Profile")
                        .font(.caption)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    
                    Spacer()
                    
                    HStack(spacing: 12) {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color.orange)
                                .frame(width: 6, height: 6)
                            Text("Current")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                        
                        HStack(spacing: 4) {
                            Circle()
                                .fill(scenario.iconColor)
                                .frame(width: 6, height: 6)
                            Text("With this change")
                                .font(.system(size: 9))
                                .foregroundColor(.secondary)
                        }
                    }
                }
                
                // Mini chart with Y-axis and grid (matching main chart)
                HStack(alignment: .top, spacing: 4) {
                    // Y-axis labels (0%, 60%, 120%) - matching main chart scale
                    VStack(alignment: .trailing, spacing: 0) {
                        ForEach([120, 60, 0], id: \.self) { percentage in
                            Text("\(percentage)%")
                                .font(.system(size: 7))
                                .foregroundColor(.secondary)
                                .frame(height: 80.0 / 3.0, alignment: .trailing) // ✅ Updated for new scale (0%, 60%, 120%)
                        }
                    }
                    .frame(width: 24)
                    
                    // Chart area
                    GeometryReader { geometry in
                        ZStack(alignment: .leading) {
                            // Background
                            RoundedRectangle(cornerRadius: 4)
                                .fill(Color.gray.opacity(0.1))
                            
                            // Energy zone grids (semi-transparent, matching main chart)
                            miniEnergyZoneGrids(width: geometry.size.width, height: geometry.size.height)
                            
                            // Baseline fill area (orange)
                            miniEnergyFillArea(
                                percentages: baselinePercentages,
                                color: .orange,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                            
                            // Scenario fill area (scenario color)
                            miniEnergyFillArea(
                                percentages: scenarioPercentages,
                                color: scenario.iconColor,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                            
                            // Baseline energy line (orange, waveform style)
                            miniEnergyLine(
                                percentages: baselinePercentages,
                                color: .orange,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                            
                            // Scenario energy line (scenario color, waveform style)
                            miniEnergyLine(
                                percentages: scenarioPercentages,
                                color: scenario.iconColor,
                                width: geometry.size.width,
                                height: geometry.size.height
                            )
                        }
                    }
                    .frame(height: 80)
                }
            }
            
            // Improvement stat
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Contribution to total")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text("\(scenario.estimatedImprovement)%")
                        .font(.title3)
                        .fontWeight(.bold)
                        .foregroundColor(scenario.iconColor)
                }
                
                Spacer()
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(scenario.iconColor.opacity(0.1))
            )
            
            // ✅ NEW: Show three metrics for baseline vs scenario
            // Use same data source and calculation logic as totalEnergyImprovement
            let baselineMetrics = OnboardingEnergyComparisonChart.calculateMetricsFromScores(baselineScores)
            let scenarioMetrics = OnboardingEnergyComparisonChart.calculateMetricsFromScores(scenario.scenarioScores)
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Energy Quality Metrics")
                    .font(.caption)
                    .fontWeight(.semibold)
                    .foregroundColor(.secondary)
                
                // Metric 1: Work Energy
                HStack {
                    Text("Focus Energy:")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Spacer()
                    HStack(spacing: 4) {
                        Text("\(baselineMetrics.workEnergyPercentage)%")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text("→")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text("\(scenarioMetrics.workEnergyPercentage)%")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundColor(scenario.iconColor)
                    }
                }
                
                // Metric 2: Peak Hours
                HStack {
                    Text("Peak Hours:")
                        .font(.caption2)
                        .foregroundColor(.secondary)
                    Spacer()
                    HStack(spacing: 4) {
                        Text("\(baselineMetrics.peakHoursCount)h")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text("→")
                            .font(.caption2)
                            .foregroundColor(.secondary)
                        Text("\(scenarioMetrics.peakHoursCount)h")
                            .font(.caption2)
                            .fontWeight(.semibold)
                            .foregroundColor(scenario.iconColor)
                    }
                }
            }
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))
            )
            .padding(.horizontal, 16)
            .padding(.top, 4)
            
            // Personified tip
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "heart.fill")
                    .foregroundColor(.pink)
                    .font(.caption)
                    .padding(.top, 2)
                
                Text(scenario.personifiedTip)
                    .font(.subheadline)
                    .foregroundColor(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(.systemGray6))
            )
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color(.systemBackground))
                .shadow(color: Color.black.opacity(0.05), radius: 8, x: 0, y: 2)
        )
    }
    
    // Mini chart helpers (matching main chart style)
    private func miniEnergyZoneGrids(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            // Low energy zone (0-40%): Red tint
            Rectangle()
                .fill(Color.red.opacity(0.05))
                .frame(width: width, height: height * 0.4)
                .offset(y: height * 0.6)
            
            // Medium energy zone (40-70%): Yellow/Orange tint
            Rectangle()
                .fill(Color.orange.opacity(0.05))
                .frame(width: width, height: height * 0.3)
                .offset(y: height * 0.3)
            
            // High energy zone (70-100%): Green tint
            Rectangle()
                .fill(Color.green.opacity(0.05))
                .frame(width: width, height: height * 0.3)
            
            // Grid lines at zone boundaries
            // 40% line (low/medium boundary)
            Path { path in
                let y = height * 0.6
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Color.gray.opacity(0.15), lineWidth: 0.5)
            
            // 70% line (medium/high boundary)
            Path { path in
                let y = height * 0.3
                path.move(to: CGPoint(x: 0, y: y))
                path.addLine(to: CGPoint(x: width, y: y))
            }
            .stroke(Color.gray.opacity(0.15), lineWidth: 0.5)
        }
    }
    
    // Fill area (matching main chart)
    private func miniEnergyFillArea(percentages: [Int], color: Color, width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard percentages.count >= 2 else { return }
            
            let points = percentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / CGFloat(percentages.count - 1)
                // ✅ FIX: Support 120% scale for peak performance display
                let normalizedPercentage = CGFloat(percentage) / 120.0  // Changed from 100.0 to 120.0
                let y = height - (height * normalizedPercentage)
                return CGPoint(x: x, y: y)
            }
            
            // Draw filled area
            path.move(to: CGPoint(x: 0, y: height))
            for point in points {
                path.addLine(to: point)
            }
            path.addLine(to: CGPoint(x: width, y: height))
            path.closeSubpath()
        }
        .fill(color.opacity(0.2))
    }
    
    // Waveform line (matching main chart with Catmull-Rom spline)
    private func miniEnergyLine(percentages: [Int], color: Color, width: CGFloat, height: CGFloat) -> some View {
        Path { path in
            guard percentages.count >= 2 else { return }
            
            let points = percentages.enumerated().map { index, percentage in
                let x = width * CGFloat(index) / CGFloat(percentages.count - 1)
                // ✅ FIX: Support 120% scale for peak performance display
                let normalizedPercentage = CGFloat(percentage) / 120.0  // Changed from 100.0 to 120.0
                // ✅ FIX: Allow values up to 120% (normalizedPercentage up to 1.0)
                let clampedPercentage = max(0.0, min(1.0, normalizedPercentage))
                let y = height - (height * clampedPercentage)
                // ✅ FIX: Clamp y to chart bounds
                let clampedY = max(0, min(height, y))
                return CGPoint(x: x, y: clampedY)
            }
            
            // Draw smooth curve using Catmull-Rom spline (matching main chart, with clamping)
            drawCatmullRomSpline(path: &path, points: points, segments: 10, chartHeight: height)
        }
        .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
    }
    
    // Catmull-Rom spline interpolation for mini charts (with clamping)
    private func drawCatmullRomSpline(path: inout Path, points: [CGPoint], segments: Int, chartHeight: CGFloat) {
        guard points.count >= 2 else { return }
        
        path.move(to: points[0])
        
        for i in 0..<(points.count - 1) {
            let p0 = i > 0 ? points[i - 1] : points[i]
            let p1 = points[i]
            let p2 = points[i + 1]
            let p3 = i + 2 < points.count ? points[i + 2] : points[i + 1]
            
            for j in 0..<segments {
                let t = CGFloat(j) / CGFloat(segments)
                var point = catmullRomInterpolate(p0: p0, p1: p1, p2: p2, p3: p3, t: t)
                
                // ✅ FIX: Clamp interpolated y-coordinate to chart bounds
                point.y = max(0, min(chartHeight, point.y))
                
                if j == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
    }
    
    private func catmullRomInterpolate(p0: CGPoint, p1: CGPoint, p2: CGPoint, p3: CGPoint, t: CGFloat) -> CGPoint {
        let t2 = t * t
        let t3 = t2 * t
        
        let c0 = -0.5 * t3 + t2 - 0.5 * t
        let c1 = 1.5 * t3 - 2.5 * t2 + 1.0
        let c2 = -1.5 * t3 + 2.0 * t2 + 0.5 * t
        let c3 = 0.5 * t3 - 0.5 * t2
        
        let x = c0 * p0.x + c1 * p1.x + c2 * p2.x + c3 * p3.x
        let y = c0 * p0.y + c1 * p1.y + c2 * p2.y + c3 * p3.y
        
        return CGPoint(x: x, y: y)
    }
}
