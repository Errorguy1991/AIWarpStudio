import AVKit
import SwiftUI

struct ModelsView: View {
    @EnvironmentObject private var store: StudioStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("RTX 4060 Models")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundColor(.white)
                        Text("Hosted & cached automatically on your laptop GPU")
                            .font(.system(size: 12))
                            .foregroundColor(WarpTheme.secondaryText)
                    }
                    Spacer()
                    Button("Refresh") {
                        Task { await store.testConnection() }
                    }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.white)
                }

                section("Face Swappers", ServerModelCatalog.swappers)
                section("Face Enhancers", ServerModelCatalog.enhancers.filter { !$0.id.isEmpty })
                section("Video / Photo Edit (WanGP)", ServerModelCatalog.editEngines)
                section("Core Utilities", ServerModelCatalog.utilities)
            }
            .padding(16)
        }
    }

    @ViewBuilder
    private func section(_ title: String, _ items: [ModelCatalogItem]) -> some View {
        Text(title)
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(WarpTheme.secondaryText)
            .padding(.top, 4)

        ForEach(items) { item in
            let installed = store.installedServerModels.contains(item.serverFileName)
                || (item.id == "kiwi_edit_instruct_only")
            WarpCard(borderColor: installed ? WarpTheme.emerald.opacity(0.4) : WarpTheme.border) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 5) {
                        Text(item.name)
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(.white)
                            .lineLimit(1)
                        if let badge = item.badge {
                            Text(badge)
                                .font(.system(size: 10, weight: .medium))
                                .foregroundColor(Color(white: 0.9))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .background(RoundedRectangle(cornerRadius: 6).fill(Color(white: 0.14)))
                                .overlay(RoundedRectangle(cornerRadius: 6).stroke(Color(white: 0.24), lineWidth: 0.75))
                                .lineLimit(1)
                        }
                    }
                    Spacer()
                    if installed {
                        HStack(spacing: 4) {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 12))
                            Text("Ready").font(.system(size: 11, weight: .semibold))
                        }
                        .foregroundColor(WarpTheme.emerald)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8).fill(WarpTheme.emerald.opacity(0.16)))
                    } else {
                        Text("Auto-fetch")
                            .font(.system(size: 11))
                            .foregroundColor(WarpTheme.secondaryText)
                    }
                }
                Text(item.spec)
                    .font(.system(size: 12))
                    .foregroundColor(WarpTheme.secondaryText)
            }
        }
    }
}

struct ExportsView: View {
    @EnvironmentObject private var store: StudioStore
    @State private var previewItem: ExportItem? = nil

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Exports")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.white)
                    Text("Finished videos & photos downloaded from your RTX 4060")
                        .font(.system(size: 12))
                        .foregroundColor(WarpTheme.secondaryText)
                }

                if store.exports.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "play.rectangle")
                            .font(.system(size: 40))
                            .foregroundColor(WarpTheme.secondaryText)
                        Text("No exports yet")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(.white)
                        Text("Run a swap in Studio or edit in Edit tab to see results here.")
                            .font(.system(size: 12))
                            .foregroundColor(WarpTheme.secondaryText)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 72)
                } else {
                    ForEach(store.exports) { item in
                        WarpCard {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(item.fileName)
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text("\(item.width)×\(item.height) • \(formatByteCount(item.sizeBytes))")
                                        .font(.system(size: 11))
                                        .foregroundColor(WarpTheme.emerald)
                                    Text(item.modelName)
                                        .font(.system(size: 11))
                                        .foregroundColor(WarpTheme.secondaryText)
                                }
                                Spacer()
                                Button {
                                    store.deleteExport(item)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundColor(WarpTheme.rose)
                                }
                            }

                            HStack(spacing: 8) {
                                Button {
                                    previewItem = item
                                } label: {
                                    Label("Open", systemImage: "play.fill")
                                        .font(.system(size: 12, weight: .bold))
                                        .foregroundColor(.black)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(RoundedRectangle(cornerRadius: 8).fill(.white))
                                }

                                Button {
                                    store.saveToPhotos(item)
                                } label: {
                                    Label("Save", systemImage: "square.and.arrow.down")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(RoundedRectangle(cornerRadius: 8).fill(WarpTheme.elevated))
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(WarpTheme.border, lineWidth: 1))
                                }

                                ShareLink(item: store.exportURL(for: item)) {
                                    Label("Share", systemImage: "square.and.arrow.up")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(.white)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(RoundedRectangle(cornerRadius: 8).fill(WarpTheme.elevated))
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(WarpTheme.border, lineWidth: 1))
                                }
                            }
                        }
                    }
                }
            }
            .padding(16)
        }
        .sheet(item: $previewItem) { item in
            let url = store.exportURL(for: item)
            NavigationStack {
                ZStack {
                    Color.black.ignoresSafeArea()
                    if item.isVideo {
                        VideoPlayer(player: AVPlayer(url: url))
                            .ignoresSafeArea(edges: .bottom)
                    } else if let img = UIImage(contentsOfFile: url.path) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                    }
                }
                .navigationTitle(item.fileName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { previewItem = nil }
                    }
                }
            }
            .preferredColorScheme(.dark)
        }
    }
}
