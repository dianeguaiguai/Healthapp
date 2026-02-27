import SwiftUI

// MARK: - Typography System
// Centralized typography system for consistent design across the app
// Based on iOS Human Interface Guidelines with custom hierarchy

extension Font {
    // MARK: - Headers
    /// Large titles for main screens (32pt, bold)
    static let h1 = Font.system(size: 32, weight: .bold, design: .default)
    
    /// Section headers and important titles (24pt, semibold)
    static let h2 = Font.system(size: 24, weight: .semibold, design: .default)
    
    /// Card titles and subsection headers (20pt, semibold)
    static let h3 = Font.system(size: 20, weight: .semibold, design: .default)
    
    /// Small headers and labels (18pt, medium)
    static let h4 = Font.system(size: 18, weight: .medium, design: .default)
    
    // MARK: - Body Text
    /// Primary body text (16pt, regular)
    static let body = Font.system(size: 16, weight: .regular, design: .default)
    
    /// Emphasized body text (16pt, medium)
    static let bodyMedium = Font.system(size: 16, weight: .medium, design: .default)
    
    /// Secondary body text (14pt, regular)
    static let bodySecondary = Font.system(size: 14, weight: .regular, design: .default)
    
    // MARK: - Small Text
    /// Caption text for labels and metadata (12pt, regular)
    static let caption = Font.system(size: 12, weight: .regular, design: .default)
    
    /// Small caption text (10pt, regular)
    static let captionSmall = Font.system(size: 10, weight: .regular, design: .default)
    
    // MARK: - Special Cases
    /// Button text (16pt, semibold)
    static let button = Font.system(size: 16, weight: .semibold, design: .default)
    
    /// Navigation bar title (17pt, semibold)
    static let navigationTitle = Font.system(size: 17, weight: .semibold, design: .default)
    
    /// Tab bar text (10pt, medium)
    static let tabBar = Font.system(size: 10, weight: .medium, design: .default)
}

// MARK: - Typography Usage Guidelines
/*
 USAGE GUIDELINES:
 
 Headers:
 - h1: Main screen titles (Home, Profile, Coach)
 - h2: Section headers within screens
 - h3: Card titles and important labels
 - h4: Small section headers
 
 Body:
 - body: Primary content text
 - bodyMedium: Emphasized content
 - bodySecondary: Secondary information
 
 Small:
 - caption: Labels, metadata, timestamps
 - captionSmall: Very small labels
 
 Special:
 - button: All button text
 - navigationTitle: Navigation bar titles
 - tabBar: Tab bar labels
 
 MIGRATION NOTES:
 - Replace .largeTitle with .h1
 - Replace .title/.title2/.title3 with .h2/.h3/.h4
 - Replace .headline with .h3 or .bodyMedium
 - Replace .body with .body
 - Replace .subheadline with .bodySecondary
 - Replace .caption with .caption
 - Replace .system(size: X, weight: Y) with appropriate semantic font
 */
