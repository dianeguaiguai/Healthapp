import SwiftUI

// MARK: - Spacing System
// Consistent spacing system based on 8pt grid
// Ensures visual harmony and reduces design inconsistencies

struct Spacing {
    // MARK: - Base Spacing (8pt grid)
    /// Extra small spacing (4pt)
    static let xs: CGFloat = 4
    
    /// Small spacing (8pt)
    static let sm: CGFloat = 8
    
    /// Medium spacing (16pt)
    static let md: CGFloat = 16
    
    /// Large spacing (24pt)
    static let lg: CGFloat = 24
    
    /// Extra large spacing (32pt)
    static let xl: CGFloat = 32
    
    /// Extra extra large spacing (48pt)
    static let xxl: CGFloat = 48
    
    // MARK: - Semantic Spacing
    /// Card internal padding
    static let cardPadding: CGFloat = md
    
    /// Section spacing between major components
    static let sectionSpacing: CGFloat = lg
    
    /// Screen edge padding
    static let screenPadding: CGFloat = lg
    
    /// Small component spacing
    static let componentSpacing: CGFloat = sm
    
    /// Medium component spacing
    static let componentSpacingMedium: CGFloat = md
}

// MARK: - Spacing Usage Guidelines
/*
 USAGE GUIDELINES:
 
 Base Spacing:
 - xs (4pt): Very tight spacing, icon to text
 - sm (8pt): Small component spacing
 - md (16pt): Standard component spacing
 - lg (24pt): Section spacing, screen padding
 - xl (32pt): Large section spacing
 - xxl (48pt): Major section breaks
 
 Semantic Spacing:
 - cardPadding: Internal card content
 - sectionSpacing: Between major sections
 - screenPadding: Screen edge margins
 - componentSpacing: Between related components
 - componentSpacingMedium: Between larger components
 
 MIGRATION NOTES:
 - Replace .padding(.horizontal, 24) with .padding(.horizontal, Spacing.screenPadding)
 - Replace .padding(.horizontal, 16) with .padding(.horizontal, Spacing.cardPadding)
 - Replace VStack(spacing: 16) with VStack(spacing: Spacing.md)
 - Replace VStack(spacing: 8) with VStack(spacing: Spacing.sm)
 - Replace VStack(spacing: 24) with VStack(spacing: Spacing.lg)
 - Replace VStack(spacing: 32) with VStack(spacing: Spacing.xl)
 */

// MARK: - Convenience Extensions
extension View {
    /// Apply standard screen padding
    func screenPadding() -> some View {
        self.padding(.horizontal, Spacing.screenPadding)
    }
    
    /// Apply card internal padding
    func cardPadding() -> some View {
        self.padding(Spacing.cardPadding)
    }
    
    /// Apply section spacing
    func sectionSpacing() -> some View {
        self.padding(.vertical, Spacing.sectionSpacing)
    }
}
