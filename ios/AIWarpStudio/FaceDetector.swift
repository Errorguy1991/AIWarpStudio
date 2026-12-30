import Foundation
import UIKit
import Vision

enum FaceDetector {
    static func detectFaces(in image: UIImage) async -> [DetectedFaceItem] {
        await withCheckedContinuation { continuation in
            guard let cgImage = image.cgImage else {
                continuation.resume(returning: [])
                return
            }

            let request = VNDetectFaceRectanglesRequest { req, _ in
                let observations = (req.results as? [VNFaceObservation]) ?? []
                let sorted = observations.sorted { $0.boundingBox.minX < $1.boundingBox.minX }
                let w = CGFloat(cgImage.width)
                let h = CGFloat(cgImage.height)

                let items: [DetectedFaceItem] = sorted.enumerated().compactMap { idx, obs in
                    let bb = obs.boundingBox
                    // Convert Vision bottom-left origin to top-left normalized box
                    let topY = 1.0 - bb.maxY
                    let rectNorm = CGRect(x: bb.minX, y: topY, width: bb.width, height: bb.height)
                    let padX = bb.width * 0.18
                    let padY = bb.height * 0.22
                    let cropRect = CGRect(
                        x: max(0, (bb.minX - padX) * w),
                        y: max(0, (topY - padY) * h),
                        width: min(w, (bb.width + padX * 2) * w),
                        height: min(h, (bb.height + padY * 2) * h)
                    )
                    guard let cropped = cgImage.cropping(to: cropRect.intersection(CGRect(x: 0, y: 0, width: w, height: h))) else {
                        return nil
                    }
                    return DetectedFaceItem(
                        index: idx,
                        boxNorm: rectNorm,
                        crop: UIImage(cgImage: cropped, scale: image.scale, orientation: .up),
                        enabled: idx == 0
                    )
                }
                continuation.resume(returning: items)
            }

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: cgOrientation(from: image.imageOrientation), options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                } catch {
                    continuation.resume(returning: [])
                }
            }
        }
    }

    private static func cgOrientation(from orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }

    static func normalizedOrientationImage(_ image: UIImage) -> UIImage {
        if image.imageOrientation == .up { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
    }
}
