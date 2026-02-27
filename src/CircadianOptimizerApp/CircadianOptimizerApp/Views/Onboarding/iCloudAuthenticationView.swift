import SwiftUI
import AuthenticationServices

struct iCloudAuthenticationView: View {
    @StateObject private var authService = iCloudAuthenticationService.shared
    @State private var emailInput = ""
    @State private var showManualEntry = false
    @State private var iCloudAvailable = false
    @State private var checkingiCloud = true
    
    let onNext: () -> Void
    let onBack: (() -> Void)?
    
    var body: some View {
        VStack(spacing: 32) {
            // Header - Registration focused
            VStack(spacing: 12) {
                Image(systemName: "icloud.fill")
                    .font(.system(size: 60))
                    .foregroundColor(.blue)
                    .padding(.top, 60)
                
                Text("Create Your Account")
                    .font(.largeTitle)
                    .fontWeight(.bold)
                
                Text("Sign in with iCloud to sync your data across all devices")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            
            if checkingiCloud {
                // Checking iCloud status
                VStack(spacing: 16) {
                    ProgressView()
                    Text("Checking iCloud availability...")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 40)
            } else if !iCloudAvailable {
                // iCloud not available
                VStack(spacing: 20) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 50))
                        .foregroundColor(.orange)
                    
                    Text("iCloud Required")
                        .font(.title2)
                        .fontWeight(.semibold)
                    
                    Text("This app requires an iCloud account to sync your data. Please sign in to iCloud in Settings to continue.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                    
                    Button(action: {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }) {
                        Text("Open Settings")
                            .font(.headline)
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(Color.blue)
                            .cornerRadius(10)
                    }
                    .padding(.horizontal)
                    .padding(.top, 20)
                }
                .padding(.vertical, 40)
            } else {
                // iCloud available - show sign in options
                VStack(spacing: 20) {
                    // Sign in with Apple (recommended for iCloud users)
                    SignInWithAppleButton(
                        onRequest: { request in
                            request.requestedScopes = [.email, .fullName]
                        },
                        onCompletion: { result in
                            handleSignInResult(result)
                        }
                    )
                    .signInWithAppleButtonStyle(.black)
                    .frame(height: 50)
                    .cornerRadius(10)
                    .padding(.horizontal)
                    
                    // Divider
                    HStack {
                        Rectangle()
                            .frame(height: 1)
                            .foregroundColor(.gray.opacity(0.3))
                        Text("OR")
                            .foregroundColor(.secondary)
                            .padding(.horizontal)
                        Rectangle()
                            .frame(height: 1)
                            .foregroundColor(.gray.opacity(0.3))
                    }
                    .padding(.horizontal)
                    
                    // Manual email entry option
                    if showManualEntry || authService.shouldShowManualEntry {
                        VStack(spacing: 16) {
                            Text("Enter your email address")
                                .font(.subheadline)
                                .foregroundColor(.secondary)
                            
                            TextField("your.email@example.com", text: $emailInput)
                                .textFieldStyle(.roundedBorder)
                                .keyboardType(.emailAddress)
                                .autocapitalization(.none)
                                .padding(.horizontal)
                            
                            Button(action: handleManualEmailEntry) {
                                if authService.isLoading {
                                    ProgressView()
                                        .progressViewStyle(CircularProgressViewStyle(tint: .white))
                                } else {
                                    Text("Continue")
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 50)
                            .background(emailInput.isEmpty || !isValidEmail(emailInput) ? Color.gray : Color.blue)
                            .foregroundColor(.white)
                            .cornerRadius(10)
                            .disabled(emailInput.isEmpty || !isValidEmail(emailInput) || authService.isLoading)
                            .padding(.horizontal)
                        }
                    } else {
                        Button(action: { showManualEntry = true }) {
                            Text("Enter email manually")
                                .font(.subheadline)
                                .foregroundColor(.blue)
                        }
                    }
                }
                .padding(.top, 20)
            }
            
            Spacer()
            
            // Error message
            if let errorMessage = authService.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
                    .padding(.horizontal)
                    .padding(.bottom, 20)
            }
        }
        .onAppear {
            checkiCloudAvailability()
        }
        .onChange(of: authService.isAuthenticated) { isAuthenticated in
            if isAuthenticated {
                onNext()
            }
        }
        .onChange(of: authService.shouldShowManualEntry) { shouldShow in
            if shouldShow {
                showManualEntry = true
            }
        }
    }
    
    private func checkiCloudAvailability() {
        Task {
            checkingiCloud = true
            iCloudAvailable = await authService.checkiCloudAvailability()
            checkingiCloud = false
        }
    }
    
    private func handleSignInResult(_ result: Result<ASAuthorization, Error>) {
        switch result {
        case .success(let authorization):
            // Process the authorization result in the service
            authService.processAppleSignInResult(authorization)
        case .failure(let error):
            authService.errorMessage = error.localizedDescription
            authService.isLoading = false
        }
    }
    
    private func handleManualEmailEntry() {
        Task {
            do {
                try await authService.setEmailManually(emailInput)
            } catch {
                authService.errorMessage = error.localizedDescription
            }
        }
    }
    
    private func isValidEmail(_ email: String) -> Bool {
        let emailRegex = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        let emailPredicate = NSPredicate(format:"SELF MATCHES %@", emailRegex)
        return emailPredicate.evaluate(with: email)
    }
}

