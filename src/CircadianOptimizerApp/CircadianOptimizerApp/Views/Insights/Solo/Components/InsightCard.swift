import SwiftUI

// MARK: - Insight Card
/// Card displaying a single insight metric
struct InsightCard: View {
    let emoji: String
    let title: String
    let value: String
    let subtitle: String
    let color: Color
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(emoji)
                .font(.system(size: 24))
            
            Text(title)
                .font(.system(size: 16))
                .foregroundColor(.primary)
            
            Text(value)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(color)
            
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color.white)
        .cornerRadius(16)
    }
}

// MARK: - Preview
struct InsightCard_Previews: PreviewProvider {
    static var previews: some View {
        LazyVGrid(columns: [
            GridItem(.flexible()),
            GridItem(.flexible())
        ], spacing: 16) {
            InsightCard(
                emoji: "🏆",
                title: "Best Day",
                value: "Monday - 75%",
                subtitle: "Keep up that routine!",
                color: .green
            )
            InsightCard(
                emoji: "📊",
                title: "Week Average",
                value: "62%",
                subtitle: "Overall energy level",
                color: .purple
            )
        }
        .padding()
    }
}







