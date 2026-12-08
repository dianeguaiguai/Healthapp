import SwiftUI

// MARK: - Family Data Sharing Consent View
/// Comprehensive privacy consent screen for family data sharing
struct FamilyDataSharingConsentView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var userPreferences = UserPreferencesManager.shared

    let onConsentGranted: () -> Void
    let onConsentDenied: () -> Void

    @State private var hasReadDisclosure = false
    @State private var hasAcceptedTerms = false
    @State private var showingDetailedExamples = false

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    headerSection
                    dataTypesSection
                    examplesSection
                    securitySection
                    controlsSection
                    consentSection
                }
                .padding(24)
            }
            .navigationTitle("Family Data Sharing")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        onConsentDenied()
                        dismiss()
                    }
                }
            }
        }
        .sheet(isPresented: $showingDetailedExamples) {
            DataSharingExamplesView()
        }
    }

    // MARK: - Header Section

    private var headerSection: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.blue.opacity(0.2), Color.purple.opacity(0.1)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 80, height: 80)

                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 32))
                    .foregroundStyle(
                        LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
            }

            VStack(spacing: 8) {
                Text("Privacy & Data Sharing")
                    .font(.system(size: 24, weight: .bold))
                    .foregroundColor(.primary)

                Text("Before joining this family, please review what data will be shared and how your privacy is protected. Sharing happens entirely through your iCloud account.")
                    .font(.system(size: 16))
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
            }
        }
    }

    // MARK: - Data Types Section

    private var dataTypesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Data That Will Be Shared")
                .font(.system(size: 20, weight: .semibold))
                .foregroundColor(.primary)

            VStack(spacing: 12) {
                dataTypeRow(
                    icon: "chart.line.uptrend.xyaxis",
                    title: "Energy Patterns",
                    description: "Your daily energy scores and patterns throughout the day",
                    color: .blue
                )

                dataTypeRow(
                    icon: "figure.walk",
                    title: "Activity Timing",
                    description: "When you exercise, take breaks, and complete focus sessions",
                    color: .green
                )

                dataTypeRow(
                    icon: "moon.fill",
                    title: "Sleep Patterns",
                    description: "Sleep timing and quality data from HealthKit",
                    color: .purple
                )

                dataTypeRow(
                    icon: "fork.knife",
                    title: "Health Actions",
                    description: "Meal timing, water intake, and recovery activities",
                    color: .orange
                )

                dataTypeRow(
                    icon: "clock.arrow.circlepath",
                    title: "Historical Data",
                    description: "Your energy and health patterns since joining the app",
                    color: .indigo
                )
            }
        }
        .padding(20)
        .background(Color.white.opacity(0.8))
        .cornerRadius(16)
        .shadow(color: .black.opacity(0.05), radius: 8, y: 2)
    }

    private func dataTypeRow(icon: String, title: String, description: String, color: Color) -> some View {
        HStack(spacing: 16) {
            Image(systemName: icon)
                .font(.system(size: 20))
                .foregroundColor(color)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(.primary)

                Text(description)
                    .font(.system(size: 14))
                    .foregroundColor(.secondary)
            }

            Spacer()

            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 16))
                .foregroundColor(.green)
        }
    }

    // MARK: - Examples Section

    private var examplesSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text("How Your Data Appears")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.primary)

                Spacer()

                Button("View Examples") {
                    showingDetailedExamples = true
                }
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(.blue)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Family members will see:")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.primary)

                VStack(alignment: .leading, spacing: 6) {
                    exampleBullet("\"Sarah has high energy right now (85%)\"")
                    exampleBullet("\"John completed a 45-min focus session\"")
                    exampleBullet("\"Mom's energy peak is usually 9-11am\"")
                    exampleBullet("\"Dad logged a recovery session after workout\"")
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Family members will NOT see:")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.red)

                VStack(alignment: .leading, spacing: 6) {
                    exampleBullet("Raw HealthKit records or medical diagnoses", isNegative: true)
                    exampleBullet("Specific meal contents or food descriptions", isNegative: true)
                    exampleBullet("Location data or calendar details", isNegative: true)
                    exampleBullet("Personal notes, journals, or private session content", isNegative: true)
                    exampleBullet("Your data on the public internet — only invited family", isNegative: true)
                }
            }
        }
        .padding(20)
        .background(Color.blue.opacity(0.05))
        .cornerRadius(16)
    }

    private func exampleBullet(_ text: String, isNegative: Bool = false) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isNegative ? "xmark.circle.fill" : "info.circle.fill")
                .font(.system(size: 12))
                .foregroundColor(isNegative ? .red : .blue)

            Text(text)
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .italic()
        }
    }

    // MARK: - Security Section

    private var securitySection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Privacy & Security")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)

            VStack(spacing: 12) {
                securityFeature(
                    icon: "lock.icloud.fill",
                    title: "Stored in Your Private iCloud",
                    description: "Family data lives in a shared zone inside your iCloud private database — never in a public, app-wide database."
                )

                securityFeature(
                    icon: "person.2.badge.key.fill",
                    title: "Apple CloudKit Sharing (CKShare)",
                    description: "Access is controlled by Apple's CloudKit sharing system. Only the specific family members you invite — and who accept — can read this data."
                )

                securityFeature(
                    icon: "shield.lefthalf.filled",
                    title: "Encrypted in Transit & at Rest",
                    description: "All sync uses Apple's standard iCloud encryption between your device and CloudKit."
                )

                securityFeature(
                    icon: "xmark.icloud.fill",
                    title: "No Server Access for Us",
                    description: "We don't run a server for your health data. It stays in your iCloud account; we never see, store, or sell it."
                )

                securityFeature(
                    icon: "person.crop.circle.badge.minus",
                    title: "Revocable at Any Time",
                    description: "Leave the family or stop sharing whenever you want. Access for past participants is revoked through CloudKit."
                )

                securityFeature(
                    icon: "trash.fill",
                    title: "Your Copy, Your Control",
                    description: "If you delete shared records or remove a member, the change syncs through CloudKit. Cached copies on other devices may persist briefly until they sync."
                )
            }
        }
        .padding(20)
        .background(Color.green.opacity(0.05))
        .cornerRadius(16)
    }

    private func securityFeature(icon: String, title: String, description: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 16))
                .foregroundColor(.green)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.primary)

                Text(description)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
            }
        }
    }

    // MARK: - Controls Section

    private var controlsSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Your Privacy Controls")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.primary)

            VStack(alignment: .leading, spacing: 8) {
                Text("After accepting, you can:")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundColor(.secondary)

                VStack(alignment: .leading, spacing: 6) {
                    controlOption("Review shared data in Family settings")
                    controlOption("Leave the family at any time")
                    controlOption("Change privacy preferences")
                    controlOption("Contact support about privacy concerns")
                }
            }
        }
        .padding(20)
        .background(Color.orange.opacity(0.05))
        .cornerRadius(16)
    }

    private func controlOption(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark.shield.fill")
                .font(.system(size: 12))
                .foregroundColor(.orange)

            Text(text)
                .font(.system(size: 14))
                .foregroundColor(.secondary)
        }
    }

    // MARK: - Consent Section

    private var consentSection: some View {
        VStack(spacing: 16) {
            VStack(spacing: 12) {
                Button(action: {
                    hasReadDisclosure.toggle()
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: hasReadDisclosure ? "checkmark.square.fill" : "square")
                            .font(.system(size: 18))
                            .foregroundColor(hasReadDisclosure ? .blue : .gray)

                        Text("I have read and understand what data will be shared with family members through my iCloud account")
                            .font(.system(size: 14))
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.leading)

                        Spacer()
                    }
                }

                Button(action: {
                    hasAcceptedTerms.toggle()
                }) {
                    HStack(spacing: 12) {
                        Image(systemName: hasAcceptedTerms ? "checkmark.square.fill" : "square")
                            .font(.system(size: 18))
                            .foregroundColor(hasAcceptedTerms ? .blue : .gray)

                        Text("I consent to sharing this data via Apple's CloudKit Sharing with the family members I invite, and understand I can revoke access at any time")
                            .font(.system(size: 14))
                            .foregroundColor(.primary)
                            .multilineTextAlignment(.leading)

                        Spacer()
                    }
                }
            }

            Button(action: {
                userPreferences.grantFamilyDataSharingConsent()
                onConsentGranted()
                dismiss()
            }) {
                HStack(spacing: 8) {
                    Image(systemName: "shield.checkered")
                        .font(.system(size: 16))

                    Text("Accept & Join Family")
                        .font(.system(size: 18, weight: .semibold))
                }
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    bothChecked ?
                    LinearGradient(
                        colors: [Color.blue, Color.purple],
                        startPoint: .leading,
                        endPoint: .trailing
                    ) :
                    LinearGradient(colors: [Color.gray], startPoint: .leading, endPoint: .trailing)
                )
                .cornerRadius(16)
                .shadow(color: bothChecked ? Color.blue.opacity(0.3) : .clear, radius: 8, y: 4)
            }
            .disabled(!bothChecked)

            Button(action: {
                onConsentDenied()
                dismiss()
            }) {
                Text("Decline & Go Back")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(.secondary)
                    .padding(.vertical, 8)
            }
        }
    }

    private var bothChecked: Bool {
        hasReadDisclosure && hasAcceptedTerms
    }
}

// MARK: - Data Sharing Examples View
/// Detailed examples of how shared data appears to family members
struct DataSharingExamplesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    Text("How Your Data Appears to Family")
                        .font(.system(size: 24, weight: .bold))
                        .padding(.top, 20)

                    exampleCard(
                        title: "Energy Patterns",
                        examples: [
                            "\"Sarah: 85% energy (Peak time)\"",
                            "\"John's energy typically dips at 2pm\"",
                            "\"Mom has been maintaining good energy this week\""
                        ],
                        color: .blue
                    )

                    exampleCard(
                        title: "Activity & Focus",
                        examples: [
                            "\"Dad completed a 60-minute deep work session\"",
                            "\"Sarah logged a 30-minute recovery break\"",
                            "\"John's focus streak: 5 days\""
                        ],
                        color: .green
                    )

                    exampleCard(
                        title: "Health Actions",
                        examples: [
                            "\"Mom logged breakfast at 8:30am\"",
                            "\"Sarah drank water 6 times today\"",
                            "\"Dad completed evening recovery routine\""
                        ],
                        color: .orange
                    )

                    exampleCard(
                        title: "Sleep & Recovery",
                        examples: [
                            "\"John went to bed at 10:30pm last night\"",
                            "\"Sarah got 7.5 hours of sleep\"",
                            "\"Mom's sleep quality was good\""
                        ],
                        color: .purple
                    )
                }
                .padding(24)
            }
            .navigationTitle("Data Examples")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Close") {
                        dismiss()
                    }
                }
            }
        }
    }

    private func exampleCard(title: String, examples: [String], color: Color) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title)
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(color)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(examples, id: \.self) { example in
                    HStack(spacing: 8) {
                        Image(systemName: "quote.bubble.fill")
                            .font(.system(size: 12))
                            .foregroundColor(color)

                        Text(example)
                            .font(.system(size: 14))
                            .foregroundColor(.secondary)
                            .italic()
                    }
                }
            }
        }
        .padding(20)
        .background(color.opacity(0.05))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(color.opacity(0.2), lineWidth: 1)
        )
    }
}

// MARK: - Preview
struct FamilyDataSharingConsentView_Previews: PreviewProvider {
    static var previews: some View {
        FamilyDataSharingConsentView(
            onConsentGranted: { print("Consent granted") },
            onConsentDenied: { print("Consent denied") }
        )
    }
}