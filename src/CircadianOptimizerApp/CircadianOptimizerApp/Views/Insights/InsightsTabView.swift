import SwiftUI

// MARK: - Insights Tab View
/// Main insights tab with Solo and Family mode selector
struct InsightsTabView: View {
    @State private var selectedMode: Mode = .solo
    
    enum Mode {
        case solo
        case family
    }
    
    var body: some View {
        VStack(spacing: 0) {
            // Title and subtitle
            headerSection
            
            // Tab selector
            tabSelector
            
            // Content - only the active mode is rendered to conserve memory
            if selectedMode == .solo {
                SoloModeContainer()
            } else {
                FamilyModeView()
            }
        }
        // Background uses parent's oceanDepthGradient from MainAppView
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Insights")
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(.primary)
            
            Text("Track your progress and growth")
                .font(.system(size: 16))
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 16)
    }
    
    // MARK: - Tab Selector
    
    private var tabSelector: some View {
        HStack(spacing: 0) {
            // Solo button
            Button(action: {
                withAnimation(.spring(response: 0.3)) {
                    selectedMode = .solo
                }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "person.fill")
                        .font(.system(size: 16))
                    Text("Solo")
                        .font(.system(size: 16, weight: selectedMode == .solo ? .semibold : .regular))
                }
                .foregroundColor(selectedMode == .solo ? .white : .primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    Group {
                        if selectedMode == .solo {
                            Color.green
                        } else {
                            Color.clear
                        }
                    }
                )
            }
            
            // Family button
            Button(action: {
                withAnimation(.spring(response: 0.3)) {
                    selectedMode = .family
                }
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "person.2.fill")
                        .font(.system(size: 16))
                    Text("Family")
                        .font(.system(size: 16, weight: selectedMode == .family ? .semibold : .regular))
                }
                .foregroundColor(selectedMode == .family ? .white : .primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .background(
                    Group {
                        if selectedMode == .family {
                            Color.blue
                        } else {
                            Color.clear
                        }
                    }
                )
            }
        }
        .background(Color.white)
        .cornerRadius(25)
        .shadow(color: .black.opacity(0.1), radius: 4, y: 2)
        .padding(.horizontal, 16)
        .padding(.top, 8)
    }
}

// MARK: - Preview
struct InsightsTabView_Previews: PreviewProvider {
    static var previews: some View {
        InsightsTabView()
    }
}

