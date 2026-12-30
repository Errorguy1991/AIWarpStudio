import PhotosUI
import SwiftUI

private let editPresets: [(String, String)] = [
    ("Red Dress", "Change the person's outfit to an elegant red dress while keeping their face, pose and motion unchanged."),
    ("Black Suit", "Change the person's clothing to a tailored black formal suit with a crisp white shirt."),
    ("Sunglasses", "Add stylish black sunglasses onto the person's face."),
    ("New BG", "Replace the background with a modern minimalist luxury studio interior."),
    ("Beach", "Change the background to a sunny tropical beach with ocean waves."),
    ("Remove BG Person", "Remove any extra people from the background.")
]

struct EditView: View {
    @EnvironmentObject private var store: StudioStore
    @State private var mediaPickerItem: PhotosPickerItem? = nil

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("AI Text Edit")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.white)
                        Text("Offline RTX 4060 • Powered by WanGP")
                            .font(.system(size: 12))
                            .foregroundColor(WarpTheme.secondaryText)
                    }
                    Spacer()
                    MetaBadge(text: store.serverOnline ? "GPU Ready" : "GPU Offline", color: store.serverOnline ? WarpTheme.emerald : WarpTheme.secondaryText)
                }

                // Engine Selector
                WarpCard {
                    Text("Edit Engine")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(.white)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ServerModelCatalog.editEngines) { eng in
                                let selected = store.editEngine == eng.id
                                Button {
                                    store.editEngine = eng.id
                                } label: {
                                    Text(eng.name)
                                        .font(.system(size: 12, weight: selected ? .semibold : .regular))
                                        .foregroundColor(selected ? .black : .white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Capsule().fill(selected ? Color.white : WarpTheme.elevated))
                                        .overlay(Capsule().stroke(selected ? Color.white : WarpTheme.border, lineWidth: 1))
                                }
                            }
                        }
                    }
                    if let current = ServerModelCatalog.editEngines.first(where: { $0.id == store.editEngine }) {
                        Text(current.spec)
                            .font(.system(size: 11))
                            .foregroundColor(WarpTheme.secondaryText)
                    }
                }

                // Photo or Video Picker
                WarpCard {
                    HStack {
                        Label("Photo or Video", systemImage: "photo.on.rectangle")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                        Spacer()
                        if store.editMedia != nil {
                            Button("Clear") { store.clearEditMedia() }
                                .font(.system(size: 12, weight: .medium))
                                .foregroundColor(WarpTheme.rose)
                                .padding(.trailing, 6)
                        }
                        PhotosPicker(selection: $mediaPickerItem, matching: .any(of: [.images, .videos])) {
                            Text(store.editMedia == nil ? "Select" : "Change")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white)
                        }
                    }

                    if let media = store.editMedia {
                        HStack(spacing: 12) {
                            if let thumb = media.thumbnail {
                                Image(uiImage: thumb)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 62, height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(media.displayName)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(.white)
                                    .lineLimit(1)
                                Text("\(media.isVideo ? "Video" : "Photo") • \(media.width)×\(media.height) • \(formatByteCount(media.sizeBytes))")
                                    .font(.system(size: 11))
                                    .foregroundColor(WarpTheme.secondaryText)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 12).fill(WarpTheme.elevated))
                    } else {
                        PhotosPicker(selection: $mediaPickerItem, matching: .any(of: [.images, .videos])) {
                            VStack(spacing: 6) {
                                Image(systemName: "plus.circle")
                                    .font(.system(size: 28))
                                    .foregroundColor(.white)
                                Text("Tap to select a photo or video")
                                    .font(.system(size: 13, weight: .medium))
                                    .foregroundColor(.white)
                                Text("Change outfits, remove objects & replace backgrounds")
                                    .font(.system(size: 11))
                                    .foregroundColor(WarpTheme.secondaryText)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                            .background(RoundedRectangle(cornerRadius: 12).fill(WarpTheme.elevated))
                        }
                    }
                }

                // Prompt Box
                WarpCard {
                    Text("Edit Instruction")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)
                    TextEditor(text: $store.editPrompt)
                        .scrollContentBackground(.hidden)
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                        .frame(minHeight: 82)
                        .padding(8)
                        .background(RoundedRectangle(cornerRadius: 12).fill(WarpTheme.elevated))
                        .overlay(RoundedRectangle(cornerRadius: 12).stroke(WarpTheme.border, lineWidth: 1))

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(editPresets, id: \.0) { label, text in
                                let selected = store.editPrompt == text
                                Button {
                                    store.editPrompt = text
                                } label: {
                                    Text(label)
                                        .font(.system(size: 11, weight: selected ? .semibold : .regular))
                                        .foregroundColor(selected ? .black : .white)
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 6)
                                        .background(Capsule().fill(selected ? Color.white : WarpTheme.elevated))
                                        .overlay(Capsule().stroke(selected ? Color.white : WarpTheme.border, lineWidth: 1))
                                }
                            }
                        }
                    }
                }

                // Controls
                WarpCard {
                    Text("Controls")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(.white)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("Prompt Strength").font(.system(size: 12)).foregroundColor(.white)
                            Spacer()
                            Text(String(format: "%.1f", store.editTextGuidance)).font(.system(size: 12)).foregroundColor(WarpTheme.secondaryText)
                        }
                        Slider(value: $store.editTextGuidance, in: 4...12).tint(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("Preserve Original").font(.system(size: 12)).foregroundColor(.white)
                            Spacer()
                            Text(String(format: "%.2f", store.editImageGuidance)).font(.system(size: 12)).foregroundColor(WarpTheme.secondaryText)
                        }
                        Slider(value: $store.editImageGuidance, in: 1.0...2.5).tint(.white)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text("Quality Steps").font(.system(size: 12)).foregroundColor(.white)
                            Spacer()
                            Text("\(store.editSteps)").font(.system(size: 12)).foregroundColor(WarpTheme.secondaryText)
                        }
                        Slider(value: Binding(get: { Double(store.editSteps) }, set: { store.editSteps = Int($0) }), in: 8...30, step: 1).tint(.white)
                    }
                }

                let ready = store.editMedia != nil && !store.editPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.progress.isRunning
                Button {
                    store.startEditExport()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "sparkles")
                        Text(store.progress.isRunning ? "Processing on RTX 4060..." : "Modify with RTX 4060")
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
        .onChange(of: mediaPickerItem) { item in
            guard let item else { return }
            Task {
                if let movie = try? await item.loadTransferable(type: VideoTransferable.self) {
                    await store.loadEditMedia(url: movie.url, isVideo: true)
                } else if let data = try? await item.loadTransferable(type: Data.self) {
                    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("edit_img_\(UUID().uuidString).jpg")
                    try? data.write(to: tmp)
                    await store.loadEditMedia(url: tmp, isVideo: false)
                }
            }
        }
    }
}
