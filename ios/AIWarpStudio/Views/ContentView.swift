import SwiftUI

struct WarpTheme {
    static let bg = Color.black
    static let card = Color(red: 0.05, green: 0.05, blue: 0.05)
    static let elevated = Color(red: 0.09, green: 0.09, blue: 0.09)
    static let border = Color(white: 0.16)
    static let secondaryText = Color(red: 0.56, green: 0.56, blue: 0.58)
    static let emerald = Color(red: 0.20, green: 0.83, blue: 0.60)
    static let rose = Color(red: 0.94, green: 0.27, blue: 0.27)
}

struct ContentView: View {
    @EnvironmentObject private var store: StudioStore

    var body: some View {
        ZStack(alignment: .bottom) {
            WarpTheme.bg.ignoresSafeArea()

            Group {
                switch store.activeTab {
                case .studio: StudioView()
                case .edit: EditView()
                case .models: ModelsView()
                case .exports: ExportsView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.bottom, store.progress.isRunning ? 148 : 82)

            VStack(spacing: 10) {
                if let toast = store.toastMessage {
                    ToastPill(text: toast)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }

                if store.progress.isRunning {
                    GlobalProgressBar(progress: store.progress) {
                        store.cancelActiveJob()
                    }
                    .padding(.horizontal, 16)
                }

                AppleGlassNavBar(activeTab: $store.activeTab)
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
            }
            .animation(.spring(response: 0.3, dampingFraction: 0.82), value: store.toastMessage)
        }
        .sheet(item: $store.pendingSourcePicker) { picker in
            SourceFacePickerSheet(picker: picker)
                .environmentObject(store)
        }
    }
}

private struct AppleGlassNavBar: View {
    @Binding var activeTab: AppTab

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { tab in
                let selected = activeTab == tab
                Button {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        activeTab = tab
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 13, weight: selected ? .semibold : .regular))
                        Text(tab.rawValue)
                            .font(.system(size: 12, weight: selected ? .semibold : .regular))
                            .lineLimit(1)
                    }
                    .foregroundColor(selected ? .white : WarpTheme.secondaryText)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity)
                    .background(
                        Capsule()
                            .fill(
                                selected
                                    ? LinearGradient(colors: [Color.white.opacity(0.18), Color.white.opacity(0.07)], startPoint: .top, endPoint: .bottom)
                                    : LinearGradient(colors: [.clear, .clear], startPoint: .top, endPoint: .bottom)
                            )
                    )
                    .overlay(
                        Capsule()
                            .stroke(
                                selected
                                    ? LinearGradient(colors: [Color.white.opacity(0.75), Color.white.opacity(0.16), Color.white.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                    : LinearGradient(colors: [.clear, .clear], startPoint: .top, endPoint: .bottom),
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(5)
        .background(.ultraThinMaterial, in: Capsule())
        .background(Capsule().fill(Color(red: 0.07, green: 0.07, blue: 0.07).opacity(0.72)))
        .overlay(
            Capsule()
                .stroke(
                    LinearGradient(colors: [Color.white.opacity(0.30), Color.white.opacity(0.06), Color.white.opacity(0.16)], startPoint: .top, endPoint: .bottom),
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(0.55), radius: 18, x: 0, y: 10)
    }
}

private struct ToastPill: View {
    let text: String

    var body: some View {
        HStack(spacing: 8) {
            Circle().fill(.white).frame(width: 6, height: 6)
            Text(text)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.white)
                .lineLimit(2)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Capsule().fill(Color(white: 0.10)))
        .overlay(Capsule().stroke(Color(white: 0.22), lineWidth: 1))
        .shadow(color: .black.opacity(0.5), radius: 10, x: 0, y: 4)
        .padding(.horizontal, 20)
    }
}

private struct GlobalProgressBar: View {
    let progress: JobProgressState
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(progress.stageLabel)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.white)
                        .lineLimit(1)
                    if progress.totalFrames > 0 {
                        let pct = Int(progress.fraction * 100)
                        Text("\(pct)% (\(progress.processedFrames)/\(progress.totalFrames)) • \(String(format: "%.1f", progress.fps)) fps • ETA \(progress.etaSeconds)s")
                            .font(.system(size: 11))
                            .foregroundColor(WarpTheme.secondaryText)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Button("Cancel", action: onCancel)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(WarpTheme.rose)
            }
            if progress.totalFrames > 0 {
                ProgressView(value: progress.fraction)
                    .tint(.white)
            } else {
                ProgressView()
                    .tint(.white)
            }
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(WarpTheme.elevated))
        .overlay(RoundedRectangle(cornerRadius: 16).stroke(WarpTheme.border, lineWidth: 1))
    }
}

struct WarpCard<Content: View>: View {
    var borderColor: Color = WarpTheme.border
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(WarpTheme.card))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(borderColor, lineWidth: 1))
    }
}

struct MetaBadge: View {
    let text: String
    var color: Color = .white

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundColor(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(RoundedRectangle(cornerRadius: 7).fill(color.opacity(0.14)))
            .lineLimit(1)
    }
}
