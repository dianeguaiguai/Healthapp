import Foundation
import SwiftUI

// MARK: - Basic Info Question View
struct BasicInfoQuestionView: View {
    @ObservedObject var onboardingManager: UserPreferencesManager
    @State private var userName = ""
    
    var body: some View {
        VStack(spacing: 20) {
            // Name Input
            VStack(alignment: .leading, spacing: 8) {
                Text("What's your name?")
                    .font(.headline)
                TextField("Enter your name", text: $userName)
                    .textFieldStyle(RoundedBorderTextFieldStyle())
                    .onChange(of: userName) { _, newValue in
                        UserDefaults.standard.set(newValue, forKey: "userName")
                    }
            }
        }
    }
}
