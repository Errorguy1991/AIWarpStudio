import AVFoundation
import Foundation
import Photos
import SwiftUI
import UIKit

@MainActor
final class StudioStore: ObservableObject {
    @Published var activeTab: AppTab = .studio
    @Published var serverURL: String = "http://msi-1.tail670856.ts.net:8787"
    @Published var serverOnline = false
    @Published var serverStatus = "Not tested"
    @Published var installedServerModels: [String] = []

    // Face Swap state
    @Published var selectedVideo: SelectedVideoInfo? = nil
    @Published var detectedFaces: [DetectedFaceItem] = []
    @Published var isAnalyzingVideo = false
    @Published var swapperModelId: String = "inswapper_128_fp16"
    @Published var enhancerModelId: String = ""
    @Published var outputResolution: OutputResolutionMode = .original
    @Published var useOcclusionMask = false
    @Published var aiUpscale = false
    @Published var colorMatch = true
    @Published var pendingSourcePicker: PendingSourcePicker? = nil

    // Edit tab state (WanGP Kiwi-Edit 5B default)
    @Published var editMedia: SelectedEditMedia? = nil
    @Published var editEngine: String = "kiwi_edit_instruct_only"
    @Published var editPrompt: String = ""
    @Published var editTextGuidance: Double = 7.5
    @Published var editImageGuidance: Double = 1.5
    @Published var editSteps: Int = 20

    // Progress & toast
    @Published var progress = JobProgressState()
    @Published var toastMessage: String? = nil
    @Published var exports: [ExportItem] = []

    private var activeJobId: String? = nil
    private var cancelled = false

    let exportsDir: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let dir = docs.appendingPathComponent("exports", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private var recordsURL: URL { exportsDir.appendingPathComponent("records.json") }

    init() {
        loadExports()
        Task { await testConnection(silent: true) }
    }

    func showToast(_ message: String) {
        toastMessage = message
        Task {
            try? await Task.sleep(nanoseconds: 2_800_000_000)
            if self.toastMessage == message {
                withAnimation { self.toastMessage = nil }
            }
        }
    }

    func testConnection(silent: Bool = false) async {
        serverStatus = "Checking..."
        do {
            let health = try await RemoteClient.checkHealth(serverURL: serverURL)
            serverOnline = health.ok
            installedServerModels = health.models_installed
            serverStatus = "Connected • \(health.gpu)"
            if !silent { showToast("Connected to \(health.gpu)") }
        } catch {
            serverOnline = false
            serverStatus = "Offline (\(error.localizedDescription))"
            if !silent { showToast("Server unreachable") }
        }
    }

    func clearSwapInputs() {
        selectedVideo = nil
        detectedFaces = []
        pendingSourcePicker = nil
        showToast("Cleared video & source face(s)")
    }

    func clearEditMedia() {
        editMedia = nil
    }

    func loadVideo(from url: URL) async {
        isAnalyzingVideo = true
        defer { isAnalyzingVideo = false }

        let localCopy = FileManager.default.temporaryDirectory.appendingPathComponent("target_\(UUID().uuidString).mp4")
        do {
            if FileManager.default.fileExists(atPath: localCopy.path) {
                try FileManager.default.removeItem(at: localCopy)
            }
            try FileManager.default.copyItem(at: url, to: localCopy)
        } catch {
            showToast("Failed to read video")
            return
        }

        let asset = AVURLAsset(url: localCopy)
        let duration = (try? await asset.load(.duration)) ?? .zero
        let tracks = (try? await asset.loadTracks(withMediaType: .video)) ?? []
        let track = tracks.first
        let natural = (try? await track?.load(.naturalSize)) ?? CGSize(width: 1080, height: 1920)
        let transform = (try? await track?.load(.preferredTransform)) ?? .identity
        let nominalFps = (try? await track?.load(.nominalFrameRate)) ?? 30
        let applied = natural.applying(transform)
        let width = max(1, Int(abs(applied.width)))
        let height = max(1, Int(abs(applied.height)))
        let sizeBytes = (try? FileManager.default.attributesOfItem(atPath: localCopy.path)[.size] as? Int64) ?? 0

        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        let sampleTime = CMTime(seconds: min(1.0, duration.seconds / 4.0), preferredTimescale: 600)
        let cgThumb = try? generator.copyCGImage(at: sampleTime, actualTime: nil)
        let preview = cgThumb.map { UIImage(cgImage: $0) }

        selectedVideo = SelectedVideoInfo(
            url: localCopy,
            displayName: url.lastPathComponent,
            width: width,
            height: height,
            durationSeconds: duration.seconds.isFinite ? duration.seconds : 0,
            fps: max(1, Int(nominalFps.rounded())),
            sizeBytes: sizeBytes,
            thumbnail: preview
        )

        if let preview {
            let norm = FaceDetector.normalizedOrientationImage(preview)
            let faces = await FaceDetector.detectFaces(in: norm)
            detectedFaces = faces
            showToast(faces.isEmpty ? "No faces detected in frame" : "Detected \(faces.count) face(s)")
        }
    }

    func assignSourcePhoto(targetFaceIndex: Int, photoData: Data, forceShowPicker: Bool = false) async {
        guard let raw = UIImage(data: photoData) else {
            showToast("Could not decode photo")
            return
        }
        let img = FaceDetector.normalizedOrientationImage(raw)
        let tempURL = FileManager.default.temporaryDirectory.appendingPathComponent("src_\(UUID().uuidString).jpg")
        guard let jpg = img.jpegData(compressionQuality: 0.94) else { return }
        try? jpg.write(to: tempURL)

        let faces = await FaceDetector.detectFaces(in: img)
        if faces.isEmpty {
            showToast("No face found in photo")
            return
        }
        if faces.count == 1 && !forceShowPicker {
            if let idx = detectedFaces.firstIndex(where: { $0.index == targetFaceIndex }) {
                detectedFaces[idx].sourceURL = tempURL
                detectedFaces[idx].sourceCrop = faces[0].crop
                detectedFaces[idx].sourceFaceIndex = 0
                detectedFaces[idx].enabled = true
                showToast("Face assigned to Swap \(targetFaceIndex + 1)")
            }
        } else {
            pendingSourcePicker = PendingSourcePicker(
                targetFaceIndex: targetFaceIndex,
                photoURL: tempURL,
                fullImage: img,
                detectedFaces: faces
            )
        }
    }

    func reopenSourcePicker(targetFaceIndex: Int) {
        guard let face = detectedFaces.first(where: { $0.index == targetFaceIndex }),
              let url = face.sourceURL,
              let data = try? Data(contentsOf: url) else { return }
        Task { await assignSourcePhoto(targetFaceIndex: targetFaceIndex, photoData: data, forceShowPicker: true) }
    }

    func confirmSourceFace(targetFaceIndex: Int, sourceFaceIndex: Int, close: Bool) {
        guard let picker = pendingSourcePicker,
              let chosen = picker.detectedFaces.first(where: { $0.index == sourceFaceIndex }),
              let idx = detectedFaces.firstIndex(where: { $0.index == targetFaceIndex }) else { return }
        detectedFaces[idx].sourceURL = picker.photoURL
        detectedFaces[idx].sourceCrop = chosen.crop
        detectedFaces[idx].sourceFaceIndex = sourceFaceIndex
        detectedFaces[idx].enabled = true
        showToast("Photo Face \(sourceFaceIndex + 1) → Swap \(targetFaceIndex + 1)")
        if close { pendingSourcePicker = nil }
    }

    func startFaceSwapExport() {
        guard let video = selectedVideo else {
            showToast("Pick a video first")
            return
        }
        let targets = detectedFaces.filter { $0.enabled && $0.sourceURL != nil }
        guard !targets.isEmpty else {
            showToast("Assign at least 1 source face")
            return
        }
        cancelled = false
        Task {
            progress = JobProgressState(isRunning: true, stageLabel: "Uploading video to RTX 4060...")
            do {
                let assignments: [[String: Any]] = targets.map { f in
                    [
                        "target_face_index": f.index,
                        "source_face_index": f.sourceFaceIndex,
                        "target_box_norm": [f.boxNorm.minX, f.boxNorm.minY, f.boxNorm.maxX, f.boxNorm.maxY]
                    ]
                }
                var cfg: [String: Any] = [
                    "swapper_model": swapperModelId,
                    "output_resolution": outputResolution.rawValue,
                    "use_occlusion_mask": useOcclusionMask,
                    "ai_upscale": aiUpscale,
                    "color_match": colorMatch,
                    "blend_strength": 0.92,
                    "assignments": assignments
                ]
                cfg["enhancer_model"] = enhancerModelId.isEmpty ? NSNull() : enhancerModelId
                let jsonData = try JSONSerialization.data(withJSONObject: cfg)
                let configString = String(data: jsonData, encoding: .utf8) ?? "{}"

                let jobId = try await RemoteClient.submitFaceSwapJob(
                    serverURL: serverURL,
                    videoURL: video.url,
                    sourceURLs: targets.compactMap { $0.sourceURL },
                    configJSON: configString
                )
                activeJobId = jobId
                try await pollUntilDone(
                    jobId: jobId,
                    isVideo: true,
                    modelLabel: ServerModelCatalog.swappers.first(where: { $0.id == swapperModelId })?.name ?? "InSwapper 128",
                    fallbackW: video.width,
                    fallbackH: video.height,
                    prefix: "AIWarp_Swap"
                )
            } catch {
                activeJobId = nil
                progress = JobProgressState(isRunning: false, stageLabel: "Failed", errorMessage: error.localizedDescription)
                showToast("Swap failed: \(error.localizedDescription)")
            }
        }
    }

    func loadEditMedia(url: URL, isVideo: Bool) async {
        let ext = isVideo ? "mp4" : "jpg"
        let localCopy = FileManager.default.temporaryDirectory.appendingPathComponent("edit_in_\(UUID().uuidString).\(ext)")
        try? FileManager.default.removeItem(at: localCopy)
        do {
            try FileManager.default.copyItem(at: url, to: localCopy)
        } catch {
            showToast("Failed to read media")
            return
        }
        let sizeBytes = (try? FileManager.default.attributesOfItem(atPath: localCopy.path)[.size] as? Int64) ?? 0
        if isVideo {
            let asset = AVURLAsset(url: localCopy)
            let duration = (try? await asset.load(.duration)) ?? .zero
            let tracks = (try? await asset.loadTracks(withMediaType: .video)) ?? []
            let natural = (try? await tracks.first?.load(.naturalSize)) ?? CGSize(width: 1080, height: 1920)
            let gen = AVAssetImageGenerator(asset: asset)
            gen.appliesPreferredTrackTransform = true
            let thumb = (try? gen.copyCGImage(at: .zero, actualTime: nil)).map { UIImage(cgImage: $0) }
            editMedia = SelectedEditMedia(url: localCopy, displayName: url.lastPathComponent, isVideo: true, width: Int(abs(natural.width)), height: Int(abs(natural.height)), durationSeconds: duration.seconds.isFinite ? duration.seconds : 0, sizeBytes: sizeBytes, thumbnail: thumb)
        } else {
            let img = UIImage(contentsOfFile: localCopy.path)
            editMedia = SelectedEditMedia(url: localCopy, displayName: url.lastPathComponent, isVideo: false, width: Int(img?.size.width ?? 0), height: Int(img?.size.height ?? 0), durationSeconds: 0, sizeBytes: sizeBytes, thumbnail: img)
        }
    }

    func startEditExport() {
        guard let media = editMedia else {
            showToast("Select a photo or video")
            return
        }
        let prompt = editPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else {
            showToast("Enter an edit instruction")
            return
        }
        cancelled = false
        Task {
            progress = JobProgressState(isRunning: true, stageLabel: "Uploading to RTX 4060...")
            do {
                let cfg: [String: Any] = [
                    "edit_engine": editEngine,
                    "is_video": media.isVideo,
                    "prompt": prompt,
                    "text_guidance": editTextGuidance,
                    "image_guidance": editImageGuidance,
                    "steps": editSteps
                ]
                let jsonData = try JSONSerialization.data(withJSONObject: cfg)
                let configString = String(data: jsonData, encoding: .utf8) ?? "{}"
                let jobId = try await RemoteClient.submitEditJob(
                    serverURL: serverURL,
                    mediaURL: media.url,
                    isVideo: media.isVideo,
                    configJSON: configString
                )
                activeJobId = jobId
                let label = ServerModelCatalog.editEngines.first(where: { $0.id == editEngine })?.name ?? editEngine
                try await pollUntilDone(
                    jobId: jobId,
                    isVideo: media.isVideo,
                    modelLabel: label,
                    fallbackW: media.width,
                    fallbackH: media.height,
                    prefix: "AIWarp_Edit"
                )
            } catch {
                activeJobId = nil
                progress = JobProgressState(isRunning: false, stageLabel: "Failed", errorMessage: error.localizedDescription)
                showToast("Edit failed: \(error.localizedDescription)")
            }
        }
    }

    private func pollUntilDone(jobId: String, isVideo: Bool, modelLabel: String, fallbackW: Int, fallbackH: Int, prefix: String) async throws {
        while !cancelled {
            try await Task.sleep(nanoseconds: 600_000_000)
            guard let poll = try? await RemoteClient.pollJob(serverURL: serverURL, jobId: jobId) else { continue }
            switch poll.status {
            case "queued", "running":
                progress = JobProgressState(
                    isRunning: true,
                    stageLabel: poll.stage,
                    processedFrames: poll.processed_frames ?? 0,
                    totalFrames: poll.total_frames ?? 0,
                    fps: poll.fps ?? 0,
                    etaSeconds: poll.eta_seconds ?? 0
                )
            case "completed":
                progress.stageLabel = "Downloading result..."
                let ext = isVideo ? "mp4" : "jpg"
                let fmt = DateFormatter()
                fmt.dateFormat = "yyyyMMdd_HHmmss"
                let name = "\(prefix)_\(fmt.string(from: Date())).\(ext)"
                let dest = exportsDir.appendingPathComponent(name)
                try await RemoteClient.downloadResult(serverURL: serverURL, jobId: jobId, destURL: dest)
                let size = (try? FileManager.default.attributesOfItem(atPath: dest.path)[.size] as? Int64) ?? 0
                let item = ExportItem(
                    id: jobId,
                    fileName: name,
                    isVideo: isVideo,
                    width: poll.width ?? fallbackW,
                    height: poll.height ?? fallbackH,
                    sizeBytes: size,
                    modelName: modelLabel,
                    createdAt: Date()
                )
                exports.insert(item, at: 0)
                saveExports()
                progress = JobProgressState(isRunning: false, stageLabel: "Complete")
                activeJobId = nil
                showToast("Saved \(name)")
                return
            case "cancelled":
                progress = JobProgressState(isRunning: false, stageLabel: "Cancelled")
                activeJobId = nil
                return
            case "failed":
                throw NSError(domain: "AIWarp", code: -1, userInfo: [NSLocalizedDescriptionKey: poll.error ?? "Server error"])
            default:
                break
            }
        }
    }

    func cancelActiveJob() {
        cancelled = true
        if let jobId = activeJobId {
            Task { await RemoteClient.cancelJob(serverURL: serverURL, jobId: jobId) }
        }
        progress = JobProgressState(isRunning: false, stageLabel: "Cancelled")
        activeJobId = nil
    }

    func exportURL(for item: ExportItem) -> URL {
        exportsDir.appendingPathComponent(item.fileName)
    }

    func saveToPhotos(_ item: ExportItem) {
        let url = exportURL(for: item)
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                Task { @MainActor in self.showToast("Photos permission denied") }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                if item.isVideo {
                    PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
                } else {
                    PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
                }
            }) { ok, _ in
                Task { @MainActor in
                    self.showToast(ok ? "Saved to Photos" : "Could not save to Photos")
                }
            }
        }
    }

    func deleteExport(_ item: ExportItem) {
        try? FileManager.default.removeItem(at: exportURL(for: item))
        exports.removeAll { $0.id == item.id }
        saveExports()
    }

    private func loadExports() {
        guard let data = try? Data(contentsOf: recordsURL),
              let list = try? JSONDecoder().decode([ExportItem].self, from: data) else { return }
        exports = list.filter { FileManager.default.fileExists(atPath: exportURL(for: $0).path) }
    }

    private func saveExports() {
        if let data = try? JSONEncoder().encode(exports) {
            try? data.write(to: recordsURL)
        }
    }
}
