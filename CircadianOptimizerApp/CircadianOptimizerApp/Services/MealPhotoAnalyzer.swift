import Foundation
import UIKit
import SwiftUI

// MARK: - Meal Photo Analyzer

/// AI-powered meal photo classification for paid tier users
/// Analyzes meal photos to automatically determine quality score
class MealPhotoAnalyzer {
    
    // MARK: - Configuration
    
    private struct AnalysisConstants {
        static let maxImageSize: CGFloat = 1024  // Resize images to max 1024px
        static let compressionQuality: CGFloat = 0.8
        static let apiTimeout: TimeInterval = 10.0
    }
    
    // MARK: - Dependencies
    
    private let apiService: MealPhotoAPIService
    private let userPreferences: UserPreferencesManager
    
    // MARK: - Initialization
    
    init(
        apiService: MealPhotoAPIService? = nil,
        userPreferences: UserPreferencesManager = UserPreferencesManager.shared
    ) {
        self.apiService = apiService ?? MealPhotoAPIService()
        self.userPreferences = userPreferences
    }
    
    // MARK: - Public API
    
    /// Analyze a meal photo and return quality score and food detection
    func analyzeMealPhoto(_ image: UIImage) async throws -> MealPhotoAnalysisResult {
        // Check if user has paid tier access
        guard isAvailable else {
            throw MealAnalysisError.subscriptionRequired
        }
        
        // Resize and compress image
        let processedImage = resizeImage(image, maxSize: AnalysisConstants.maxImageSize)
        guard let imageData = processedImage.jpegData(compressionQuality: AnalysisConstants.compressionQuality) else {
            throw MealAnalysisError.imageProcessingFailed
        }
        
        // Call API service
        let result = try await apiService.analyzeImage(imageData)
        
        AppLogger.info("[MEAL_PHOTO] Analyzed meal photo: quality=\(result.qualityScore), confidence=\(result.confidence)", category: .ai)
        
        return result
    }
    
    /// Check if photo analysis is available for current user
    var isAvailable: Bool {
        // TODO: Implement actual subscription checking
        // For now, return false (paid feature)
        return false
    }
    
    // MARK: - Private Methods
    
    /// Resize image to maximum size while maintaining aspect ratio
    private func resizeImage(_ image: UIImage, maxSize: CGFloat) -> UIImage {
        let size = image.size
        
        // If image is already smaller, return as-is
        if size.width <= maxSize && size.height <= maxSize {
            return image
        }
        
        // Calculate new size maintaining aspect ratio
        let ratio = min(maxSize / size.width, maxSize / size.height)
        let newSize = CGSize(width: size.width * ratio, height: size.height * ratio)
        
        UIGraphicsBeginImageContextWithOptions(newSize, false, 1.0)
        image.draw(in: CGRect(origin: .zero, size: newSize))
        let resizedImage = UIGraphicsGetImageFromCurrentImageContext()
        UIGraphicsEndImageContext()
        
        return resizedImage ?? image
    }
}

// MARK: - Meal Photo API Service

/// Service for communicating with meal photo analysis API
class MealPhotoAPIService {
    
    // MARK: - Configuration
    
    private struct APIConstants {
        // TODO: Replace with actual API endpoint
        static let apiEndpoint = "https://api.circadianoptimizer.com/v1/analyze-meal"
        static let apiKeyHeader = "X-API-Key"
        static let timeout: TimeInterval = 10.0
    }
    
    // MARK: - Public API
    
    /// Analyze image data and return meal analysis result
    func analyzeImage(_ imageData: Data) async throws -> MealPhotoAnalysisResult {
        // TODO: Implement actual API call
        // For now, return mock result for development
        
        #if DEBUG
        // Mock implementation for testing
        return createMockAnalysis(imageData: imageData)
        #else
        // Production: Make actual API call
        return try await performAPICall(imageData: imageData)
        #endif
    }
    
    // MARK: - Private Methods
    
    /// Perform actual API call to meal analysis service
    private func performAPICall(imageData: Data) async throws -> MealPhotoAnalysisResult {
        guard let url = URL(string: APIConstants.apiEndpoint) else {
            throw MealAnalysisError.invalidEndpoint
        }
        
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = APIConstants.timeout
        
        // Add API key if available
        if let apiKey = getAPIKey() {
            request.setValue(apiKey, forHTTPHeaderField: APIConstants.apiKeyHeader)
        }
        
        // Encode image as base64
        let base64Image = imageData.base64EncodedString()
        let requestBody: [String: Any] = [
            "image": base64Image,
            "model_version": "1.0"
        ]
        
        request.httpBody = try JSONSerialization.data(withJSONObject: requestBody)
        
        // Perform request
        let (data, response) = try await URLSession.shared.data(for: request)
        
        guard let httpResponse = response as? HTTPURLResponse else {
            throw MealAnalysisError.invalidResponse
        }
        
        guard httpResponse.statusCode == 200 else {
            throw MealAnalysisError.serverError(statusCode: httpResponse.statusCode)
        }
        
        // Decode response
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try decoder.decode(MealPhotoAnalysisResult.self, from: data)
    }
    
    /// Create mock analysis for development/testing
    private func createMockAnalysis(imageData: Data) -> MealPhotoAnalysisResult {
        // Simulate analysis delay
        Thread.sleep(forTimeInterval: 0.5)
        
        // Mock analysis: randomly assign quality based on image size (larger = more food = potentially higher quality)
        let imageSize = imageData.count
        let qualityScore: Int
        if imageSize > 500_000 {
            qualityScore = Int.random(in: 3...5)  // Larger images = better meals
        } else {
            qualityScore = Int.random(in: 1...3)  // Smaller images = simpler meals
        }
        
        return MealPhotoAnalysisResult(
            qualityScore: qualityScore,
            confidence: Double.random(in: 0.7...0.95),
            detectedFoods: mockDetectedFoods(quality: qualityScore),
            processingLevel: mockProcessingLevel(quality: qualityScore),
            macroEstimate: mockMacroEstimate(quality: qualityScore),
            analysisTimestamp: Date(),
            modelVersion: "1.0-mock"
        )
    }
    
    /// Mock detected foods based on quality
    private func mockDetectedFoods(quality: Int) -> [String] {
        switch quality {
        case 1...2:
            return ["Processed foods", "Fast food", "Fried items"]
        case 3:
            return ["Mixed vegetables", "Protein source", "Grains"]
        case 4...5:
            return ["Whole foods", "Fresh vegetables", "Lean protein", "Healthy fats"]
        default:
            return ["Food items"]
        }
    }
    
    /// Mock processing level
    private func mockProcessingLevel(quality: Int) -> String {
        switch quality {
        case 1...2: return "highly_processed"
        case 3: return "minimally_processed"
        case 4...5: return "whole_foods"
        default: return "unknown"
        }
    }
    
    /// Mock macro estimate
    private func mockMacroEstimate(quality: Int) -> MacroEstimate? {
        switch quality {
        case 1...2:
            return MacroEstimate(
                proteinPercent: 15.0,
                carbPercent: 60.0,
                fatPercent: 25.0,
                fiberGrams: 5.0,
                sugarGrams: 30.0
            )
        case 3:
            return MacroEstimate(
                proteinPercent: 25.0,
                carbPercent: 45.0,
                fatPercent: 30.0,
                fiberGrams: 10.0,
                sugarGrams: 15.0
            )
        case 4...5:
            return MacroEstimate(
                proteinPercent: 30.0,
                carbPercent: 35.0,
                fatPercent: 35.0,
                fiberGrams: 20.0,
                sugarGrams: 5.0
            )
        default:
            return nil
        }
    }
    
    /// Get API key from configuration
    private func getAPIKey() -> String? {
        // TODO: Get from secure storage or environment
        return ProcessInfo.processInfo.environment["MEAL_ANALYSIS_API_KEY"]
    }
}

// MARK: - Errors

enum MealAnalysisError: LocalizedError {
    case subscriptionRequired
    case imageProcessingFailed
    case invalidEndpoint
    case serverError(statusCode: Int)
    case invalidResponse
    case networkError(Error)
    
    var errorDescription: String? {
        switch self {
        case .subscriptionRequired:
            return "Meal photo analysis requires AI Enhanced or AI Pro subscription"
        case .imageProcessingFailed:
            return "Failed to process meal image"
        case .invalidEndpoint:
            return "Invalid API endpoint configuration"
        case .serverError(let code):
            return "Server error: HTTP \(code)"
        case .invalidResponse:
            return "Invalid response from analysis service"
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        }
    }
}

