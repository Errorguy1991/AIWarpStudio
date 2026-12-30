import Foundation
import UIKit

enum AppTab: String, CaseIterable, Identifiable {
    case studio = "Studio"
    case edit = "Edit"
    case models = "Models"
    case exports = "Exports"

    var id: String { rawValue }
    var systemImage: String {
        switch self {
        case .studio: return "sparkles"
        case .edit: return "wand.and.stars"
        case .models: return "square.3.layers.3d"
        case .exports: return "play.rectangle"
        }
    }
}

enum OutputResolutionMode: String, CaseIterable, Identifiable {
    case original = "ORIGINAL"
    case hd1080 = "HD_1080"
    case hd720 = "HD_720"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .original: return "Original"
        case .hd1080: return "1080p FHD"
        case .hd720: return "720p Fast"
        }
    }
}

struct ModelCatalogItem: Identifiable {
    let id: String
    let name: String
    let category: String
    let spec: String
    let badge: String?
    let serverFileName: String
}

enum ServerModelCatalog {
    static let swappers: [ModelCatalogItem] = [
        ModelCatalogItem(id: "inswapper_128_fp16", name: "InSwapper 128", category: "Face Swappers", spec: "128px • Fast CUDA likeness", badge: "Recommended", serverFileName: "inswapper_128.onnx"),
        ModelCatalogItem(id: "hyperswap_256_fp16", name: "HyperSwap 256", category: "Face Swappers", spec: "256px • Higher native sharpness", badge: "HD", serverFileName: "hyperswap_1a_256.onnx"),
        ModelCatalogItem(id: "simswap_256_fp16", name: "SimSwap 256", category: "Face Swappers", spec: "256px • Strong expressions", badge: nil, serverFileName: "simswap_256.onnx")
    ]

    static let enhancers: [ModelCatalogItem] = [
        ModelCatalogItem(id: "", name: "None (Fastest)", category: "Face Enhancers", spec: "Skip restoration for peak FPS", badge: nil, serverFileName: ""),
        ModelCatalogItem(id: "gpen_bfr_256_fp16", name: "GPEN-BFR-512", category: "Face Enhancers", spec: "512px • Crisp sharpening", badge: "Fast", serverFileName: "GPEN-BFR-512.onnx"),
        ModelCatalogItem(id: "gfpgan_1_4_fp16", name: "GFPGAN v1.4", category: "Face Enhancers", spec: "512px • Eyes, teeth & skin", badge: "Sharp", serverFileName: "gfpgan_1.4.onnx"),
        ModelCatalogItem(id: "codeformer_fp16", name: "CodeFormer", category: "Face Enhancers", spec: "512px • Heavy low-light restore", badge: nil, serverFileName: "codeformer.onnx")
    ]

    static let editEngines: [ModelCatalogItem] = [
        ModelCatalogItem(id: "kiwi_edit_instruct_only", name: "WanGP Kiwi-Edit 5B", category: "Video / Photo Edit", spec: "Outfit, objects & BG edits (INT8)", badge: "Default", serverFileName: "wan2.2_kiwi_edit_5B_instruct_only_quanto_mbf16_int8.safetensors"),
        ModelCatalogItem(id: "chrono_edit_distill", name: "WanGP Chrono 14B", category: "Video / Photo Edit", spec: "High-detail photo instruction edit", badge: "Photo", serverFileName: "chrono_edit_distill"),
        ModelCatalogItem(id: "instruct_pix2pix", name: "InstructPix2Pix", category: "Video / Photo Edit", spec: "Fast lighting & style changes", badge: "Fast", serverFileName: "instruct-pix2pix")
    ]

    static let utilities: [ModelCatalogItem] = [
        ModelCatalogItem(id: "xseg_256", name: "XSeg Occlusion Mask", category: "Core Utilities", spec: "Keeps hands, hair & glasses in front", badge: "Core", serverFileName: "xseg.onnx"),
        ModelCatalogItem(id: "real_esrgan_x2", name: "Real-ESRGAN 2x", category: "Core Utilities", spec: "Tiled AI upscale up to 4K", badge: "Upscale", serverFileName: "real_esrgan_x2_fp16.onnx")
    ]
}

struct SelectedVideoInfo {
    let url: URL
    let displayName: String
    let width: Int
    let height: Int
    let durationSeconds: Double
    let fps: Int
    let sizeBytes: Int64
    let thumbnail: UIImage?

    var resolutionLabel: String { "\(width)×\(height)" }
    var durationLabel: String {
        let s = max(0, Int(durationSeconds))
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}

struct DetectedFaceItem: Identifiable {
    let id = UUID()
    let index: Int
    let boxNorm: CGRect // top-left normalized (0..1)
    let crop: UIImage
    var enabled: Bool = true
    var sourceURL: URL? = nil
    var sourceCrop: UIImage? = nil
    var sourceFaceIndex: Int = 0
}

struct PendingSourcePicker: Identifiable {
    let id = UUID()
    let targetFaceIndex: Int
    let photoURL: URL
    let fullImage: UIImage
    let detectedFaces: [DetectedFaceItem]
}

struct SelectedEditMedia {
    let url: URL
    let displayName: String
    let isVideo: Bool
    let width: Int
    let height: Int
    let durationSeconds: Double
    let sizeBytes: Int64
    let thumbnail: UIImage?
}

struct JobProgressState {
    var isRunning = false
    var stageLabel = "Idle"
    var processedFrames = 0
    var totalFrames = 0
    var fps: Double = 0
    var etaSeconds = 0
    var errorMessage: String? = nil

    var fraction: Double {
        totalFrames > 0 ? min(1, max(0, Double(processedFrames) / Double(totalFrames))) : 0
    }
}

struct ExportItem: Identifiable, Codable {
    let id: String
    let fileName: String
    let isVideo: Bool
    let width: Int
    let height: Int
    let sizeBytes: Int64
    let modelName: String
    let createdAt: Date
}

func formatByteCount(_ bytes: Int64) -> String {
    guard bytes > 0 else { return "0 B" }
    let mb = Double(bytes) / (1024 * 1024)
    if mb >= 1024 { return String(format: "%.2f GB", mb / 1024) }
    if mb >= 1 { return String(format: "%.1f MB", mb) }
    return "\(bytes / 1024) KB"
}
