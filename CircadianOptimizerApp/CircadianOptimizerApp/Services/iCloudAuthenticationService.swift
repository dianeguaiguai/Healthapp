import Foundation
import CloudKit
import AuthenticationServices
import UIKit

/// Handles iCloud authentication using Sign in with Apple
class iCloudAuthenticationService: NSObject, ObservableObject {
    static let shared = iCloudAuthenticationService()
    
    @Published var isAuthenticated = false
    @Published var userEmail: String?
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var shouldShowManualEntry: Bool = false
    
    private let cloudKitService = CloudKitService.shared
    
    private override init() {
        super.init()
        loadAuthState()
    }
    
    // MARK: - iCloud Account Check
    
    /// Check if iCloud account is available
    func checkiCloudAvailability() async -> Bool {
        do {
            let accountStatus = try await cloudKitService.checkAccountStatus()
            return accountStatus == .available
        } catch {
            AppLogger.error("[iCloudAuth] Failed to check account status: \(error)", category: .general)
            return false
        }
    }
    
    // MARK: - Sign in with Apple (for iCloud users)
    
    /// Process Sign in with Apple result (called from button's completion handler)
    func processAppleSignInResult(_ authorization: ASAuthorization) {
        isLoading = true
        errorMessage = nil
        
        // Process the authorization directly
        if let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential {
            // Get email
            if let email = appleIDCredential.email {
                // First time sign in - email is provided
                self.userEmail = email.lowercased()
                UserPreferencesManager.shared.userEmail = email.lowercased()
                AppLogger.info("[iCloudAuth] Sign in with Apple - email provided: \(email)", category: .general)
            } else {
                // Subsequent sign ins - email might not be provided
                // Check if we already have it stored (in memory or UserDefaults)
                if self.userEmail == nil {
                    // Check UserDefaults for previously stored email
                    if let storedEmail = UserPreferencesManager.shared.userEmail {
                        // Use stored email from previous session
                        self.userEmail = storedEmail.lowercased()
                        AppLogger.info("[iCloudAuth] Using stored email from previous session: \(storedEmail)", category: .general)
                    } else {
                        // No email available - automatically show manual entry instead of error
                        AppLogger.info("[iCloudAuth] Email not provided, showing manual entry option", category: .general)
                        Task { @MainActor in
                            self.isLoading = false
                            self.shouldShowManualEntry = true
                            self.errorMessage = nil // Don't show error, just show manual entry
                        }
                        return
                    }
                }
            }
            
            // Verify iCloud is available
            Task {
                do {
                    guard await checkiCloudAvailability() else {
                        await MainActor.run {
                            self.errorMessage = "iCloud account is not available. Please sign in to iCloud in Settings."
                            self.isAuthenticated = false
                            self.isLoading = false
                        }
                        return
                    }
                    
                    await MainActor.run {
                        self.isAuthenticated = true
                        self.isLoading = false
                        self.errorMessage = nil
                        self.saveAuthState()
                        AppLogger.info("[iCloudAuth] Successfully authenticated with email: \(self.userEmail ?? "unknown")", category: .general)
                    }
                }
            }
        }
    }
    
    // MARK: - Manual Email Entry (fallback)
    
    /// Set email manually (if user prefers not to use Sign in with Apple)
    func setEmailManually(_ email: String) async throws {
        // Validate email
        guard isValidEmail(email) else {
            throw AuthError.invalidEmail
        }
        
        // Check iCloud is available
        guard await checkiCloudAvailability() else {
            throw AuthError.iCloudNotAvailable
        }
        
        // Get user record ID to confirm iCloud account
        guard let _ = try await cloudKitService.getCurrentUserRecordID() else {
            throw AuthError.iCloudNotAvailable
        }
        
        // Store email
        await MainActor.run {
            self.userEmail = email.lowercased()
            UserPreferencesManager.shared.userEmail = email.lowercased()
            self.isAuthenticated = true
            self.isLoading = false
            self.shouldShowManualEntry = false // Reset flag after successful manual entry
            self.errorMessage = nil
            self.saveAuthState()
        }
        
        AppLogger.info("[iCloudAuth] Email set manually: \(email)", category: .general)
    }
    
    // MARK: - Sign Out
    
    func signOut() {
        userEmail = nil
        isAuthenticated = false
        UserPreferencesManager.shared.userEmail = nil
        saveAuthState()
    }
    
    // MARK: - Helpers
    
    private func isValidEmail(_ email: String) -> Bool {
        let emailRegex = "[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\\.[A-Za-z]{2,64}"
        let emailPredicate = NSPredicate(format:"SELF MATCHES %@", emailRegex)
        return emailPredicate.evaluate(with: email)
    }
    
    private func saveAuthState() {
        UserDefaults.standard.set(userEmail, forKey: "user_email")
        UserDefaults.standard.set(isAuthenticated, forKey: "is_authenticated")
    }
    
    private func loadAuthState() {
        userEmail = UserDefaults.standard.string(forKey: "user_email")
        isAuthenticated = UserDefaults.standard.bool(forKey: "is_authenticated")
        
        // ✅ FIX: Defer @Published property update to avoid publishing during view updates
        if let email = userEmail {
            DispatchQueue.main.async {
                UserPreferencesManager.shared.userEmail = email
            }
        }
    }
}

// MARK: - ASAuthorizationControllerDelegate
extension iCloudAuthenticationService: ASAuthorizationControllerDelegate {
    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        if let appleIDCredential = authorization.credential as? ASAuthorizationAppleIDCredential {
            // Get email
            if let email = appleIDCredential.email {
                // First time sign in - email is provided
                self.userEmail = email.lowercased()
                UserPreferencesManager.shared.userEmail = email.lowercased()
                AppLogger.info("[iCloudAuth] Sign in with Apple - email provided: \(email)", category: .general)
            } else {
                // Subsequent sign ins - email might not be provided
                // Check if we already have it stored (in memory or UserDefaults)
                if self.userEmail == nil {
                    // Check UserDefaults for previously stored email
                    if let storedEmail = UserPreferencesManager.shared.userEmail {
                        // Use stored email from previous session
                        self.userEmail = storedEmail.lowercased()
                        AppLogger.info("[iCloudAuth] Using stored email from previous session: \(storedEmail)", category: .general)
                    } else {
                        // No email available - automatically show manual entry instead of error
                        AppLogger.info("[iCloudAuth] Email not provided, showing manual entry option", category: .general)
                        Task { @MainActor in
                            self.isLoading = false
                            self.shouldShowManualEntry = true
                            self.errorMessage = nil // Don't show error, just show manual entry
                        }
                        return
                    }
                }
            }
            
            // Verify iCloud is available
            Task {
                do {
                    guard await checkiCloudAvailability() else {
                        await MainActor.run {
                            self.errorMessage = "iCloud account is not available. Please sign in to iCloud in Settings."
                            self.isAuthenticated = false
                            self.isLoading = false
                        }
                        return
                    }
                    
                    await MainActor.run {
                        self.isAuthenticated = true
                        self.isLoading = false
                        self.errorMessage = nil
                        self.saveAuthState()
                        AppLogger.info("[iCloudAuth] Successfully authenticated with email: \(self.userEmail ?? "unknown")", category: .general)
                    }
                }
            }
        }
    }
    
    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        AppLogger.error("[iCloudAuth] Sign in with Apple failed: \(error)", category: .general)
        Task { @MainActor in
            if let authError = error as? ASAuthorizationError {
                switch authError.code {
                case .canceled:
                    self.errorMessage = "Sign in was cancelled"
                default:
                    self.errorMessage = error.localizedDescription
                }
            } else {
                self.errorMessage = error.localizedDescription
            }
            self.isLoading = false
        }
    }
}

// MARK: - ASAuthorizationControllerPresentationContextProviding
extension iCloudAuthenticationService: ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        // Get the current window
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first {
            return window
        }
        // Fallback (shouldn't happen)
        return UIApplication.shared.windows.first!
    }
}

enum AuthError: Error, LocalizedError {
    case invalidEmail
    case iCloudNotAvailable
    case signInCancelled
    case unknownError
    
    var errorDescription: String? {
        switch self {
        case .invalidEmail:
            return "Please enter a valid email address"
        case .iCloudNotAvailable:
            return "iCloud account is not available. Please sign in to iCloud in Settings."
        case .signInCancelled:
            return "Sign in was cancelled"
        case .unknownError:
            return "An unknown error occurred"
        }
    }
}

