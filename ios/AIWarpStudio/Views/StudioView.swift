import PhotosUI
import SwiftUI
import UniformTypeIdentifiers

struct StudioView: View {
    @EnvironmentObject private var store: StudioStore
    @State private var videoPickerItem: PhotosPickerItem? = nil
    @State private var singlePhotoItem: PhotosPickerItem? = nil
    @State private var multiPhotoItems: [PhotosPickerItem] = []
    @State private var pendingTargetFaceIdx: Int? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                // Header
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AI Warp Studio")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.white)
                        Text("RTX 4060 GPU Engine • iOS & iPadOS")
                            .font(.system(size: 12))
                            .foregroundColor(WarpTheme.secondaryText)
                    }
                    Spacer()
                    HStack(spacing: 6) {
                        Circle()
                            .fill(store.serverOnline ? WarpTheme.emerald : WarpTheme.rose)
                            .frame(width: 7, height: 7)
                        Text(store.serverOnline ? "Online" : "Offline")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(.white)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(WarpTheme.elevated))
                    .overlay(Capsule().stroke(WarpTheme.border, lineWidth: 1))
                }

                // Server Card
                WarpCard(borderColor: store.serverOnline ? WarpTheme.emerald.opacity(0.45) : WarpTheme.border) {
                    HStack {
                        Label("RTX 4060 Server", systemImage: "bolt.fill")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                        Text(store.serverOnline ? "ONLINE" : "OFFLINE")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(store.serverOnline ? WarpTheme.emerald : WarpTheme.rose)
                    }

                    TextField("Server URL", text: $store.serverURL)
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(WarpTheme.elevated))
                        .overlay(RoundedRectangle(cornerRadius: 10).stroke(WarpTheme.border, lineWidth: 1))

                    HStack(spacing: 8) {
                        presetButton("Tailscale") {
                            store.serverURL = "http://msi-1.tail670856.ts.net:8787"
                            Task { await store.testConnection() }
                        }
                        presetButton("Wi-Fi") {
                            store.serverURL = "http://192.168.68.54:8787"
                            Task { await store.testConnection() }
                        }
                        Button {
                            Task { await store.testConnection() }
                        } label: {
                            Text("Test")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(.white))
                        }
                    }

                    Text(store.serverStatus)
                        .font(.system(size: 11))
                        .foregroundColor(store.serverOnline ? WarpTheme.emerald : WarpTheme.secondaryText)
                }

                // Target Video Card (compact)
                WarpCard {
                    HStack {
                        Label("Target Video", systemImage: "play.rectangle")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                        if store.selectedVideo != nil {
                            Button("Clear") { store.clearSwapInputs() }
                                .font(.system(size: 13, weight: .medium))
                                .foregroundColor(WarpTheme.rose)
                                .padding(.trailing, 6)
                        }
                        PhotosPicker(selection: $videoPickerItem, matching: .videos) {
                            Text(store.selectedVideo == nil ? "Select Video" : "Change")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(.white)
                        }
                    }

                    if store.isAnalyzingVideo {
                        HStack(spacing: 12) {
                            ProgressView().tint(.white)
                            Text("Analyzing video & detecting faces...")
                                .font(.system(size: 13))
                                .foregroundColor(WarpTheme.secondaryText)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .background(RoundedRectangle(cornerRadius: 12).fill(WarpTheme.elevated))
                    } else if let vid = store.selectedVideo {
                        HStack(spacing: 12) {
                            if let thumb = vid.thumbnail {
                                Image(uiImage: thumb)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 62, height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            VStack(alignment: .leading, spacing: 6) {
                                Text(vid.displayName)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                HStack(spacing: 6) {
                                    MetaBadge(text: vid.resolutionLabel)
                                    MetaBadge(text: "\(vid.fps) fps")
                                    MetaBadge(text: vid.durationLabel)
                                }
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(WarpTheme.elevated))
                    } else {
                        PhotosPicker(selection: $videoPickerItem, matching: .videos) {
                            VStack(spacing: 6) {
                                Image(systemName: "plus.rectangle.on.rectangle")
                                    .font(.system(size: 28))
                                    .foregroundColor(.white)
                                Text("Tap to pick a 1080p or 4K video")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundColor(.white)
                                Text("Supports 1, 2, or more faces simultaneously")
                                    .font(.system(size: 11))
                                    .foregroundColor(WarpTheme.secondaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 28)
                            .background(RoundedRectangle(cornerRadius: 12).fill(WarpTheme.elevated))
                        }
                    }
                }

                // Detected Faces
                if !store.detectedFaces.isEmpty {
                    WarpCard {
                        HStack {
                            Text("Target Faces (\(store.detectedFaces.filter { $0.enabled }.count) active)")
                                .font(.system(size: 15, weight: .semibold))
                                .foregroundColor(.white)
                            Spacer()
                            if store.detectedFaces.count > 1 {
                                PhotosPicker(selection: $multiPhotoItems, maxSelectionCount: 5, matching: .images) {
                                    Label("Multi-Pick", systemImage: "photo.on.rectangle.angled")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(.white)
                                }
                            }
                        }

                        ForEach(store.detectedFaces.indices, id: \.self) { i in
                            let face = store.detectedFaces[i]
                            HStack(spacing: 10) {
                                Button {
                                    store.detectedFaces[i].enabled.toggle()
                                } label: {
                                    Image(systemName: face.enabled ? "checkmark.square.fill" : "square")
                                        .foregroundColor(face.enabled ? .white : WarpTheme.secondaryText)
                                        .font(.system(size: 20))
                                }

                                Image(uiImage: face.crop)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 46, height: 46)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))

                                Image(systemName: "arrow.right")
                                    .font(.system(size: 12))
                                    .foregroundColor(WarpTheme.secondaryText)

                                PhotosPicker(selection: $singlePhotoItem, matching: .images) {
                                    if let sc = face.sourceCrop {
                                        Image(uiImage: sc)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 46, height: 46)
                                            .clipShape(RoundedRectangle(cornerRadius: 10))
                                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(WarpTheme.emerald, lineWidth: 1))
                                    } else {
                                        Image(systemName: "person.crop.rectangle.badge.plus")
                                            .font(.system(size: 18))
                                            .foregroundColor(.white)
                                            .frame(width: 46, height: 46)
                                            .background(RoundedRectangle(cornerRadius: 10).fill(WarpTheme.bg))
                                            .overlay(RoundedRectangle(cornerRadius: 10).stroke(WarpTheme.border, lineWidth: 1))
                                    }
                                }
                                .simultaneousGesture(TapGesture().onEnded {
                                    pendingTargetFaceIdx = face.index
                                })

                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Face \(face.index + 1)")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(.white)
                                    Text(face.sourceURL != nil ? "Photo assigned" : "Tap icon to pick")
                                        .font(.system(size: 11))
                                        .foregroundColor(face.sourceURL != nil ? WarpTheme.emerald : WarpTheme.secondaryText)
                                }
                                Spacer()
                                if face.sourceURL != nil {
                                    Button("Face") {
                                        store.reopenSourcePicker(targetFaceIndex: face.index)
                                    }
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundColor(.white)
                                }
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 12).fill(WarpTheme.elevated))
                        }
                    }
                }

                // Pipeline Settings
                WarpCard {
                    Label("AI Pipeline Settings", systemImage: "slider.horizontal.3")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)

                    Picker("Swapper", selection: $store.swapperModelId) {
                        ForEach(ServerModelCatalog.swappers) { m in
                            Text(m.name).tag(m.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.white)

                    Picker("Enhancer", selection: $store.enhancerModelId) {
                        ForEach(ServerModelCatalog.enhancers) { m in
                            Text(m.name).tag(m.id)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(.white)

                    Picker("Resolution", selection: $store.outputResolution) {
                        ForEach(OutputResolutionMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)

                    Toggle("XSeg Occlusion Mask", isOn: $store.useOcclusionMask)
                        .tint(WarpTheme.emerald)
                        .font(.system(size: 13))
                    Toggle("AI Upscale 2× (Real-ESRGAN)", isOn: $store.aiUpscale)
                        .tint(WarpTheme.emerald)
                        .font(.system(size: 13))
                    Toggle("Skin Tone Color Match", isOn: $store.colorMatch)
                        .tint(WarpTheme.emerald)
                        .font(.system(size: 13))
                }

                // CTA
                let ready = store.selectedVideo != nil
                    && store.detectedFaces.contains(where: { $0.enabled && $0.sourceURL != nil })
                    && !store.progress.isRunning
                Button {
                    store.startFaceSwapExport()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                        Text(store.progress.isRunning ? "Processing on RTX 4060..." : "Send to RTX 4060 (\(store.outputResolution.label))")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .foregroundColor(ready ? .black : WarpTheme.secondaryText)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background(RoundedRectangle(cornerRadius: 16).fill(ready ? Color.white : WarpTheme.elevated))
                }
                .disabled(!ready)
            }
            .padding(16)
        }
        .onChange(of: videoPickerItem) { item in
            guard let item else { return }
            Task {
                if let movie = try? await item.loadTransferable(type: VideoTransferable.self) {
                    await store.loadVideo(from: movie.url)
                }
            }
        }
        .onChange(of: singlePhotoItem) { item in
            guard let item, let targetIdx = pendingTargetFaceIdx else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    await store.assignSourcePhoto(targetFaceIndex: targetIdx, photoData: data)
                }
                singlePhotoItem = nil
                pendingTargetFaceIdx = nil
            }
        }
        .onChange(of: multiPhotoItems) { items in
            guard !items.isEmpty else { return }
            Task {
                for (idx, item) in items.enumerated() {
                    if idx < store.detectedFaces.count,
                       let data = try? await item.loadTransferable(type: Data.self) {
                        await store.assignSourcePhoto(targetFaceIndex: store.detectedFaces[idx].index, photoData: data)
                    }
                }
                multiPhotoItems = []
            }
        }
    }

    private func presetButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(RoundedRectangle(cornerRadius: 8).fill(WarpTheme.elevated))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(WarpTheme.border, lineWidth: 1))
        }
    }
}

struct SourceFacePickerSheet: View {
    @EnvironmentObject private var store: StudioStore
    let picker: PendingSourcePicker

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    Image(uiImage: picker.fullImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 260)
                        .clipShape(RoundedRectangle(cornerRadius: 12))

                    ForEach(picker.detectedFaces) { srcFace in
                        HStack(spacing: 12) {
                            Image(uiImage: srcFace.crop)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 50, height: 50)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            Text("Face \(srcFace.index + 1)")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(.white)
                            Spacer()
                            if store.detectedFaces.count > 1 {
                                ForEach(store.detectedFaces.prefix(2)) { tgt in
                                    Button("Swap \(tgt.index + 1)") {
                                        store.confirmSourceFace(targetFaceIndex: tgt.index, sourceFaceIndex: srcFace.index, close: false)
                                    }
                                    .font(.system(size: 12, weight: .medium))
                                    .foregroundColor(.white)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 6)
                                    .background(RoundedRectangle(cornerRadius: 8).fill(WarpTheme.elevated))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(WarpTheme.border, lineWidth: 1))
                                }
                            } else {
                                Button("Use") {
                                    store.confirmSourceFace(targetFaceIndex: picker.targetFaceIndex, sourceFaceIndex: srcFace.index, close: true)
                                }
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.black)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(RoundedRectangle(cornerRadius: 8).fill(.white))
                            }
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(WarpTheme.card))
                    }
                }
                .padding(16)
            }
            .background(WarpTheme.bg.ignoresSafeArea())
            .navigationTitle("\(picker.detectedFaces.count) Faces Found")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { store.pendingSourcePicker = nil }
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct VideoTransferable: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let copy = FileManager.default.temporaryDirectory.appendingPathComponent("picked_\(UUID().uuidString).mp4")
            try FileManager.default.copyItem(at: received.file, to: copy)
            return Self(url: copy)
        }
    }
}
