//
//  CircularProgressView.swift
//  CircadianOptimizerApp
//
//  Created for Enhanced Onboarding - Phase 1.3
//  Reusable circular progress indicator component
//

import SwiftUI

struct CircularProgressView: View {
    let progress: Double // 0.0 - 1.0
    let text: String
    var lineWidth: CGFloat = 8
    var size: CGFloat = 60
    var color: Color = .primaryRed
    
    var body: some View {
        ZStack {
            // Background circle
            Circle()
                .stroke(
                    color.opacity(0.2),
                    lineWidth: lineWidth
                )
            
            // Progress circle
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    color,
                    style: StrokeStyle(
                        lineWidth: lineWidth,
                        lineCap: .round
                    )
                )
                .rotationEffect(.degrees(-90))
                .animation(.easeOut, value: progress)
            
            // Center text
            Text(text)
                .font(.caption)
                .fontWeight(.bold)
                .foregroundColor(.primary)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - With Label Variant

struct CircularProgressWithLabel: View {
    let progress: Double
    let current: Int
    let total: Int
    let label: String
    var size: CGFloat = 80
    
    var body: some View {
        VStack(spacing: 8) {
            CircularProgressView(
                progress: progress,
                text: "\(current)/\(total)",
                size: size
            )
            
            Text(label)
                .font(.caption)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Previews

#Preview("Basic") {
    CircularProgressView(
        progress: 0.65,
        text: "65%"
    )
}

#Preview("With Label") {
    CircularProgressWithLabel(
        progress: 0.35,
        current: 7,
        total: 20,
        label: "Blocks Completed"
    )
}

#Preview("Multiple Sizes") {
    HStack(spacing: 24) {
        CircularProgressView(
            progress: 0.25,
            text: "25%",
            size: 40
        )
        
        CircularProgressView(
            progress: 0.5,
            text: "50%",
            size: 60
        )
        
        CircularProgressView(
            progress: 0.75,
            text: "75%",
            size: 80
        )
    }
    .padding()
}



