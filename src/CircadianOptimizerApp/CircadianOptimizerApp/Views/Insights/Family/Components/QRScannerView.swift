import SwiftUI
import AVFoundation

// MARK: - QR Scanner View
/// In-app QR code scanner for scanning family invite codes.
/// Uses AVFoundation — no third-party dependencies.
struct QRScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var hasScannedResult = false
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var torchOn = false

    /// Called when a valid invite is scanned — provides (inviterId, inviterName, shareURLString?)
    let onInviteScanned: (String, String, String?) -> Void

    var body: some View {
        NavigationView {
            ZStack {
                // Camera preview
                QRCameraPreview(onCodeScanned: handleScannedCode, torchOn: $torchOn)
                    .ignoresSafeArea()

                // Overlay with viewfinder
                VStack {
                    Spacer()

                    // Viewfinder frame
                    ZStack {
                        // Corner brackets
                        viewfinderCorners
                            .frame(width: 250, height: 250)

                        if hasScannedResult {
                            Image(systemName: "checkmark.circle.fill")
                                .font(.system(size: 60))
                                .foregroundColor(.green)
                                .transition(.scale.combined(with: .opacity))
                        }
                    }
                    .animation(.spring(response: 0.3), value: hasScannedResult)

                    Spacer()

                    // Instructions
                    VStack(spacing: 12) {
                        Text("Point your camera at the QR code")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundColor(.white)

                        Text("The invite code will be detected automatically")
                            .font(.system(size: 13))
                            .foregroundColor(.white.opacity(0.7))
                    }
                    .padding(.bottom, 40)
                }

                // Top bar overlay
                VStack {
                    HStack {
                        Spacer()
                        // Torch toggle
                        Button(action: { torchOn.toggle() }) {
                            Image(systemName: torchOn ? "flashlight.on.fill" : "flashlight.off.fill")
                                .font(.system(size: 18))
                                .foregroundColor(.white)
                                .padding(10)
                                .background(Color.black.opacity(0.4))
                                .clipShape(Circle())
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    Spacer()
                }
            }
            .navigationTitle("Scan QR Code")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarColorScheme(.dark, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarBackground(Color.black.opacity(0.6), for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Cancel") { dismiss() }
                        .foregroundColor(.white)
                }
            }
            .alert("Scan Error", isPresented: $showError) {
                Button("OK") {}
            } message: {
                Text(errorMessage)
            }
        }
    }

    // MARK: - Viewfinder Corners

    private var viewfinderCorners: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let len: CGFloat = 30
            let lw: CGFloat = 4

            Path { path in
                // Top-left
                path.move(to: CGPoint(x: 0, y: len))
                path.addLine(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: len, y: 0))
                // Top-right
                path.move(to: CGPoint(x: w - len, y: 0))
                path.addLine(to: CGPoint(x: w, y: 0))
                path.addLine(to: CGPoint(x: w, y: len))
                // Bottom-right
                path.move(to: CGPoint(x: w, y: h - len))
                path.addLine(to: CGPoint(x: w, y: h))
                path.addLine(to: CGPoint(x: w - len, y: h))
                // Bottom-left
                path.move(to: CGPoint(x: len, y: h))
                path.addLine(to: CGPoint(x: 0, y: h))
                path.addLine(to: CGPoint(x: 0, y: h - len))
            }
            .stroke(Color.white, lineWidth: lw)
        }
    }

    // MARK: - Handle Scanned Code

    private func handleScannedCode(_ code: String) {
        // Prevent double-processing
        guard !hasScannedResult else { return }

        guard let url = URL(string: code) else {
            errorMessage = "This QR code doesn't contain a valid invite."
            showError = true
            return
        }
        
        // Token-based format: circadianoptimizer://join?token=TOKEN
        // Route through DeepLinkManager which does the CloudKit fetch.
        if url.scheme == "circadianoptimizer" && url.host == "join",
           let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let _ = components.queryItems?.first(where: { $0.name == "token" })?.value {
            hasScannedResult = true
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                dismiss()
                DeepLinkManager.shared.handleURL(url)
            }
            return
        }

        // Legacy direct format: circadianoptimizer://join?id=...&name=...
        if let info = QRCodeService.shared.extractDirectInviteInfo(from: url) {
            hasScannedResult = true
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                dismiss()
                onInviteScanned(info.inviterId, info.inviterName, info.shareURLString)
            }
            return
        }

        // Legacy token path: circadianoptimizer://invite/TOKEN or HTTPS universal links
        if let _ = QRCodeService.shared.extractInviteToken(from: url) {
            hasScannedResult = true
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                dismiss()
                DeepLinkManager.shared.handleURL(url)
            }
            return
        }

        errorMessage = "This QR code doesn't contain a valid invite. Make sure you're scanning a CircadianOptimizer invite code."
        showError = true
    }
}

// MARK: - Camera Preview (UIViewControllerRepresentable)

private struct QRCameraPreview: UIViewControllerRepresentable {
    let onCodeScanned: (String) -> Void
    @Binding var torchOn: Bool

    func makeUIViewController(context: Context) -> QRScannerViewController {
        let vc = QRScannerViewController()
        vc.onCodeScanned = onCodeScanned
        return vc
    }

    func updateUIViewController(_ uiViewController: QRScannerViewController, context: Context) {
        uiViewController.setTorch(on: torchOn)
    }
}

// MARK: - Scanner View Controller

private class QRScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCodeScanned: ((String) -> Void)?
    private var captureSession: AVCaptureSession?
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var hasScanned = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupCamera()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        startScanning()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopScanning()
    }

    private func setupCamera() {
        let session = AVCaptureSession()

        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else {
            AppLogger.warning("[QRScanner] No video capture device available", category: .general)
            return
        }

        guard let videoInput = try? AVCaptureDeviceInput(device: videoCaptureDevice) else {
            AppLogger.warning("[QRScanner] Could not create video input", category: .general)
            return
        }

        if session.canAddInput(videoInput) {
            session.addInput(videoInput)
        } else {
            AppLogger.warning("[QRScanner] Could not add video input to session", category: .general)
            return
        }

        let metadataOutput = AVCaptureMetadataOutput()
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        } else {
            AppLogger.warning("[QRScanner] Could not add metadata output to session", category: .general)
            return
        }

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.frame = view.bounds
        preview.videoGravity = .resizeAspectFill
        view.layer.addSublayer(preview)

        self.captureSession = session
        self.previewLayer = preview
    }

    private func startScanning() {
        guard let session = captureSession, !session.isRunning else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }

    private func stopScanning() {
        guard let session = captureSession, session.isRunning else { return }
        session.stopRunning()
    }

    func setTorch(on: Bool) {
        guard let device = AVCaptureDevice.default(for: .video),
              device.hasTorch else { return }
        try? device.lockForConfiguration()
        device.torchMode = on ? .on : .off
        device.unlockForConfiguration()
    }

    // MARK: - AVCaptureMetadataOutputObjectsDelegate

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !hasScanned,
              let metadataObject = metadataObjects.first,
              let readableObject = metadataObject as? AVMetadataMachineReadableCodeObject,
              let stringValue = readableObject.stringValue else {
            return
        }

        hasScanned = true
        AppLogger.info("[QRScanner] Scanned code: \(stringValue)", category: .general)
        onCodeScanned?(stringValue)
    }
}

// MARK: - Preview
struct QRScannerView_Previews: PreviewProvider {
    static var previews: some View {
        QRScannerView { inviterId, inviterName, shareURLString in
            print("Scanned invite from \(inviterName) (id: \(inviterId))")
        }
    }
}
