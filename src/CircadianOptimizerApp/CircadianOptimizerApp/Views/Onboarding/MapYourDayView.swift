import SwiftUI

struct MapYourDayView: View {
    let onNext: () -> Void
    let onBack: () -> Void
    
    @State private var animateItems = false
    
    private let habits: [(icon: String, label: String, color: Color)] = [
        ("drop.fill", "Hydration", .blue),
        ("cup.and.saucer.fill", "Coffee & Caffeine", .brown),
        ("fork.knife", "Meals & Nutrition", .orange),
        ("moon.zzz.fill", "Sleep Schedule", .indigo),
        ("briefcase.fill", "Work Hours", .gray),
        ("figure.run", "Exercise", .green),
        ("sun.max.fill", "Daylight Exposure", .yellow)
    ]
    
    var body: some View {
        ScrollView {
            VStack(spacing: 32) {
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
                
                VStack(spacing: 12) {
                    Text("Let's map your day")
                        .font(.largeTitle)
                        .fontWeight(.bold)

                    Text("A few quick questions about how you eat, sleep, and move — and we'll build something that feels like it was made just for you. There are no wrong answers, only your answers.")
                        .font(.body)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                }
                
                // 24-hour ring illustration
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.15), lineWidth: 12)
                        .frame(width: 180, height: 180)
                    
                    // Day arc (top half)
                    Circle()
                        .trim(from: 0.0, to: 0.5)
                        .stroke(
                            LinearGradient(colors: [.orange, .yellow], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .frame(width: 180, height: 180)
                        .rotationEffect(.degrees(-90))
                    
                    // Night arc (bottom half)
                    Circle()
                        .trim(from: 0.5, to: 1.0)
                        .stroke(
                            LinearGradient(colors: [.indigo, .purple.opacity(0.6)], startPoint: .leading, endPoint: .trailing),
                            style: StrokeStyle(lineWidth: 12, lineCap: .round)
                        )
                        .frame(width: 180, height: 180)
                        .rotationEffect(.degrees(-90))
                    
                    VStack(spacing: 4) {
                        Image(systemName: "clock.fill")
                            .font(.system(size: 28))
                            .foregroundColor(.purple)
                        Text("24h")
                            .font(.title2)
                            .fontWeight(.bold)
                        Text("Your rhythm")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .padding(.vertical, 8)
                
                // "After this, you'll have" benefits card
                VStack(alignment: .leading, spacing: 12) {
                    Text("After this, you'll have:")
                        .font(.headline)
                        .padding(.horizontal)

                    ForEach([
                        ("chart.xyaxis.line", "Your personal 24-hour energy chart"),
                        ("moon.stars.fill", "Optimal windows for deep work and recovery"),
                        ("bed.double.fill", "A sleep & wake timing tailored to your rhythm")
                    ], id: \.0) { icon, label in
                        HStack(spacing: 12) {
                            Image(systemName: icon)
                                .font(.system(size: 15, weight: .medium))
                                .foregroundColor(.purple)
                                .frame(width: 22)
                            Text(label)
                                .font(.subheadline)
                                .foregroundColor(.primary)
                        }
                        .padding(.horizontal)
                    }
                }
                .padding(.vertical, 12)
                .background(Color.white)
                .cornerRadius(20)
                .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
                .padding(.horizontal)

                VStack(alignment: .leading, spacing: 12) {
                    Text("We'll cover:")
                        .font(.headline)
                        .padding(.horizontal)
                    
                    ForEach(Array(habits.enumerated()), id: \.offset) { index, habit in
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 10)
                                    .fill(habit.color.opacity(0.15))
                                    .frame(width: 40, height: 40)
                                Image(systemName: habit.icon)
                                    .foregroundColor(habit.color)
                                    .font(.system(size: 18))
                            }
                            
                            Text(habit.label)
                                .font(.body)
                                .fontWeight(.medium)
                            
                            Spacer()
                            
                            Image(systemName: "chevron.right")
                                .font(.caption)
                                .foregroundColor(.gray.opacity(0.5))
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 6)
                        .opacity(animateItems ? 1 : 0)
                        .offset(x: animateItems ? 0 : 20)
                        .animation(.spring(response: 0.4, dampingFraction: 0.7).delay(Double(index) * 0.06), value: animateItems)
                    }
                }
                .padding(.vertical, 12)
                .background(Color.white)
                .cornerRadius(20)
                .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
                .padding(.horizontal)
                
                Text("Takes about 2 minutes")
                    .font(.subheadline)
                    .foregroundColor(.secondary)

                Button(action: {
                    HapticManager.shared.impact(style: .medium)
                    onNext()
                }) {
                    HStack(spacing: 6) {
                        Text("Let's start")
                            .fontWeight(.semibold)
                        Image(systemName: "arrow.right")
                            .font(.system(size: 14, weight: .semibold))
                    }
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
                    .shadow(color: .purple.opacity(0.3), radius: 8, y: 4)
                }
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
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                animateItems = true
            }
        }
    }
}

struct MapYourDayView_Previews: PreviewProvider {
    static var previews: some View {
        MapYourDayView(onNext: {}, onBack: {})
    }
}
