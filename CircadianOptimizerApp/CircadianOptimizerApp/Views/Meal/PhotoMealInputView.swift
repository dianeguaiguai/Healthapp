import SwiftUI
import PhotosUI
import UIKit
import Foundation

// MARK: - Photo Meal Input View

/// AI-powered meal photo analysis for paid tier users
/// Allows users to upload a photo of their meal for automatic quality scoring
struct PhotoMealInputView: View {
    @Environment(\.dismiss) private var dismiss
    
    let onMealAnalyzed: (Int, MealSize, URL?) -> Void
    let onCancel: () -> Void
    
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var selectedImage: UIImage?
    @State private var isAnalyzing = false
    @State private var analysisResult: MealPhotoAnalysisResult?
    @State private var analysisError: String?
    @State private var selectedSize: MealSize = .medium
    @State private var showCamera = false
    @State private var showImagePicker = false
    @State private var sourceType: UIImagePickerController.SourceType = .camera
    
    private var photoAnalyzer: MealPhotoAnalyzer {
        MealPhotoAnalyzer()
    }
    
    var body: some View {
        NavigationView {
            ScrollView {
                VStack(spacing: 24) {
                    // Header
                    headerSection
                    
                    // Photo picker
                    photoPickerSection
                    
                    // Analysis result (if available)
                    if let result = analysisResult {
                        analysisResultSection(result: result)
                    }
                    
                    // Error message (if any)
                    if let error = analysisError {
                        errorSection(error: error)
                    }
                    
                    // Size selection (if analysis complete)
                    if analysisResult != nil {
                        sizeSelectionSection
                    }
                    
                    // Action buttons
                    actionButtonsSection
                }
                .padding(24)
            }
            .navigationTitle("AI Meal Analysis")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") {
                        onCancel()
                    }
                }
            }
            .sheet(isPresented: $showCamera) {
                ImagePicker(
                    sourceType: .camera,
                    selectedImage: $selectedImage
                )
            }
            .sheet(isPresented: $showImagePicker) {
                ImagePicker(
                    sourceType: sourceType,
                    selectedImage: $selectedImage
                )
            }
            .onChange(of: selectedPhoto) { _, newItem in
                Task {
                    await loadPhoto(from: newItem)
                }
            }
            .onChange(of: selectedImage) { _, newImage in
                if newImage != nil {
                    // Reset analysis when new image is selected
                    analysisResult = nil
                    analysisError = nil
                }
            }
        }
    }
    
    // MARK: - Header Section
    
    private var headerSection: some View {
        VStack(spacing: 8) {
            Image(systemName: "camera.fill")
                .font(.system(size: 48))
                .foregroundColor(.purple)
            
            Text("Take a Photo of Your Meal")
                .font(.title2)
                .fontWeight(.bold)
            
            Text("AI will analyze the photo and determine meal quality automatically")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
    }
    
    // MARK: - Photo Picker Section
    
    private var photoPickerSection: some View {
        VStack(spacing: 16) {
            if let image = selectedImage {
                // Show selected/captured image
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 300)
                    .cornerRadius(16)
                    .overlay(
                        RoundedRectangle(cornerRadius: 16)
                            .stroke(Color.purple, lineWidth: 2)
                    )
                
                // Action buttons for captured image
                HStack(spacing: 12) {
                    // Retake button
                    Button(action: {
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            showCamera = true
                        } else {
                            analysisError = "Camera is not available on this device"
                        }
                    }) {
                        HStack {
                            Image(systemName: "camera.fill")
                            Text("Retake")
                        }
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.purple)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(10)
                    }
                    
                    // Choose different photo
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        HStack {
                            Image(systemName: "photo.badge.plus")
                            Text("Choose Different")
                        }
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.purple)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(10)
                    }
                }
            } else {
                // Photo capture/selection options
                VStack(spacing: 12) {
                    // Take Photo button (primary action)
                    Button(action: {
                        // Check if camera is available
                        if UIImagePickerController.isSourceTypeAvailable(.camera) {
                            showCamera = true
                        } else {
                            analysisError = "Camera is not available on this device"
                        }
                    }) {
                        VStack(spacing: 12) {
                            Image(systemName: "camera.fill")
                                .font(.system(size: 40))
                                .foregroundColor(.white)
                            
                            Text("Take Photo")
                                .font(.headline)
                                .foregroundColor(.white)
                            
                            Text("Capture your meal now")
                                .font(.caption)
                                .foregroundColor(.white.opacity(0.9))
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 160)
                        .background(
                            LinearGradient(
                                gradient: Gradient(colors: [Color.purple, Color.purple.opacity(0.8)]),
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .cornerRadius(16)
                    }
                    
                    // Or divider
                    HStack {
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(height: 1)
                        Text("or")
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                        Rectangle()
                            .fill(Color.gray.opacity(0.3))
                            .frame(height: 1)
                    }
                    
                    // Choose from library
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        HStack {
                            Image(systemName: "photo.on.rectangle")
                            Text("Choose from Library")
                        }
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.purple)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.purple.opacity(0.1))
                        .cornerRadius(12)
                        .overlay(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.purple.opacity(0.3), lineWidth: 1)
                        )
                    }
                }
            }
            
            // Analyze button (if photo selected/captured)
            if selectedImage != nil && analysisResult == nil {
                Button(action: {
                    analyzePhoto()
                }) {
                    HStack {
                        if isAnalyzing {
                            ProgressView()
                                .progressViewStyle(CircularProgressViewStyle(tint: .white))
                        } else {
                            Image(systemName: "sparkles")
                        }
                        Text(isAnalyzing ? "Analyzing..." : "Analyze Meal")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(isAnalyzing ? Color.gray : Color.purple)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
                .disabled(isAnalyzing)
            }
        }
    }
    
    // MARK: - Analysis Result Section
    
    private func analysisResultSection(result: MealPhotoAnalysisResult) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                Text("Analysis Complete")
                    .font(.headline)
            }
            
            // Quality score
            HStack {
                Text("Quality Score:")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
                HStack(spacing: 4) {
                    ForEach(1...5, id: \.self) { index in
                        Image(systemName: index <= result.qualityScore ? "star.fill" : "star")
                            .foregroundColor(index <= result.qualityScore ? .yellow : .gray)
                            .font(.caption)
                    }
                }
                Text("\(result.qualityScore)/5")
                    .font(.headline)
                    .foregroundColor(.primary)
            }
            
            // Confidence
            HStack {
                Text("Confidence:")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                Spacer()
                Text("\(Int(result.confidence * 100))%")
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundColor(.primary)
            }
            
            // Detected foods
            if !result.detectedFoods.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Detected Foods:")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    
                    FlowLayout(spacing: 8) {
                        ForEach(result.detectedFoods, id: \.self) { food in
                            Text(food)
                                .font(.caption)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.purple.opacity(0.1))
                                .foregroundColor(.purple)
                                .cornerRadius(8)
                        }
                    }
                }
            }
            
            // Processing level
            if !result.processingLevel.isEmpty {
                HStack {
                    Text("Processing Level:")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(result.processingLevel)
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.primary)
                }
            }
        }
        .padding(16)
        .background(Color.green.opacity(0.1))
        .cornerRadius(12)
    }
    
    // MARK: - Error Section
    
    private func errorSection(error: String) -> some View {
        HStack {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(.red)
            Text(error)
                .font(.subheadline)
                .foregroundColor(.red)
        }
        .padding(16)
        .background(Color.red.opacity(0.1))
        .cornerRadius(12)
    }
    
    // MARK: - Size Selection Section
    
    private var sizeSelectionSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Meal Size")
                .font(.headline)
            
            HStack(spacing: 12) {
                ForEach(MealSize.allCases, id: \.rawValue) { size in
                    Button(action: {
                        withAnimation {
                            selectedSize = size
                        }
                    }) {
                        VStack(spacing: 6) {
                            Image(systemName: size.icon)
                                .font(.title2)
                                .foregroundColor(selectedSize == size ? .purple : .secondary)
                            
                            Text(size.rawValue)
                                .font(.subheadline)
                                .fontWeight(.medium)
                                .foregroundColor(.primary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 10)
                                .fill(selectedSize == size ? Color.purple.opacity(0.15) : Color.gray.opacity(0.1))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10)
                                .stroke(selectedSize == size ? Color.purple : Color.clear, lineWidth: 2)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
    
    // MARK: - Action Buttons Section
    
    private var actionButtonsSection: some View {
        VStack(spacing: 12) {
            if analysisResult != nil {
                Button(action: {
                    saveMeal()
                }) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Save Meal")
                            .fontWeight(.semibold)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.purple)
                    .foregroundColor(.white)
                    .cornerRadius(12)
                }
            }
        }
    }
    
    // MARK: - Helper Methods
    
    private func loadPhoto(from item: PhotosPickerItem?) async {
        guard let item = item else { return }
        
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                await MainActor.run {
                    selectedImage = image
                    analysisResult = nil
                    analysisError = nil
                }
            }
        } catch {
            await MainActor.run {
                analysisError = "Failed to load photo: \(error.localizedDescription)"
            }
        }
    }
    
    private func analyzePhoto() {
        guard let image = selectedImage else { return }
        
        isAnalyzing = true
        analysisError = nil
        
        Task {
            do {
                let result = try await photoAnalyzer.analyzeMealPhoto(image)
                
                await MainActor.run {
                    analysisResult = result
                    isAnalyzing = false
                }
            } catch {
                await MainActor.run {
                    analysisError = "Analysis failed: \(error.localizedDescription)"
                    isAnalyzing = false
                }
            }
        }
    }
    
    private func saveMeal() {
        guard let result = analysisResult else { return }
        
        // Convert photo to URL if needed (for storage)
        var photoURL: URL? = nil
        if let image = selectedImage,
           let data = image.jpegData(compressionQuality: 0.8) {
            // In a real app, you'd save this to disk and get the URL
            // For now, we'll pass nil
            photoURL = nil
        }
        
        onMealAnalyzed(result.qualityScore, selectedSize, photoURL)
    }
}

// MARK: - Image Picker (Camera/Photo Library)

struct ImagePicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    
    var sourceType: UIImagePickerController.SourceType
    @Binding var selectedImage: UIImage?
    
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = sourceType
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }
    
    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let parent: ImagePicker
        
        init(_ parent: ImagePicker) {
            self.parent = parent
        }
        
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
            if let image = info[.originalImage] as? UIImage {
                parent.selectedImage = image
            }
            parent.dismiss()
        }
        
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}

// Note: FlowLayout is already defined in EnergyFeedbackSheet.swift, reusing it here

// MARK: - Preview

#Preview {
    PhotoMealInputView(
        onMealAnalyzed: { quality, size, url in
            print("Meal analyzed: quality=\(quality), size=\(size)")
        },
        onCancel: {}
    )
}

