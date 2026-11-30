import AVFoundation
import Photos
import SwiftUI
import UIKit

/// What has to be true before the camera can open.
enum CameraAccess {
    /// The reason the camera cannot be used, or nil when it can.
    @MainActor static func problem() async -> String? {
        guard UIImagePickerController.isSourceTypeAvailable(.camera) else { return "Camera isn't available." }
        guard await AVCaptureDevice.requestAccess(for: .video) else { return "Allow camera access in Settings." }
        let photos = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard photos == .authorized || photos == .limited else { return "Allow Focus to add photos in Settings." }
        return nil
    }
}

/// Adds one photo to the library. Not on the main actor: Photos runs the change on its own queue.
nonisolated func saveToPhotos(_ jpeg: Data) async throws {
    try await PHPhotoLibrary.shared().performChanges {
        PHAssetCreationRequest.forAsset().addResource(with: .photo, data: jpeg, options: nil)
    }
}

/// Apple's camera, photos only.
struct CameraView: UIViewControllerRepresentable {
    /// Called with the photo, or nil when the user cancels.
    let onFinish: (Data?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        private let onFinish: (Data?) -> Void

        init(onFinish: @escaping (Data?) -> Void) { self.onFinish = onFinish }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            onFinish((info[.originalImage] as? UIImage)?.jpegData(compressionQuality: 0.9))
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            onFinish(nil)
        }
    }
}
