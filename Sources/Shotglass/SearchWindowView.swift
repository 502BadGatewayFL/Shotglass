import AppKit
import SwiftUI

struct SearchWindowView: View {
    @EnvironmentObject private var appState: AppState
    @FocusState private var searchFocused: Bool

    var body: some View {
        ZStack {
            VisualEffectBackground()
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header

                HStack(spacing: 0) {
                    ResultsList()
                        .environmentObject(appState)
                        .frame(width: 360)

                    Divider()

                    PreviewPane(item: appState.selectedItem)
                        .environmentObject(appState)
                        .frame(minWidth: 480)
                }
            }
        }
        .onAppear {
            searchFocused = true
            appState.refreshSearch()
        }
        .onChange(of: appState.query) {
            appState.refreshSearch()
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search screenshots", text: $appState.query)
                    .textFieldStyle(.plain)
                    .focused($searchFocused)
                    .font(.system(size: 18, weight: .medium))
                if !appState.query.isEmpty {
                    Button {
                        appState.query = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 14)
            .frame(height: 46)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))

            Button {
                appState.openFolder()
            } label: {
                Image(systemName: "folder")
                    .frame(width: 32, height: 32)
            }
            .help("Open Screenshots Folder")

            Button {
                appState.scan()
            } label: {
                if appState.isIndexing {
                    ProgressView()
                        .controlSize(.small)
                        .frame(width: 32, height: 32)
                } else {
                    Image(systemName: "arrow.clockwise")
                        .frame(width: 32, height: 32)
                }
            }
            .help("Re-index")
        }
        .padding(.horizontal, 18)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }
}

struct ResultsList: View {
    @EnvironmentObject private var appState: AppState

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("\(appState.results.count) screenshots")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            ScrollView {
                LazyVStack(spacing: 6) {
                    ForEach(appState.results) { item in
                        ScreenshotRow(
                            item: item,
                            isSelected: appState.selectedItem?.id == item.id
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            appState.selectedItem = item
                        }
                        .contextMenu {
                            Button("Open") { appState.open(item) }
                            Button("Reveal in Finder") { appState.reveal(item) }
                            Divider()
                            Button("Move to Trash", role: .destructive) { appState.delete(item) }
                        }
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 14)
            }
        }
        .background(Color.primary.opacity(0.025))
    }
}

struct ScreenshotRow: View {
    let item: ScreenshotItem
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 12) {
            ThumbnailView(url: item.url)
                .frame(width: 92, height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .overlay {
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(.quaternary, lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.filename)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.middle)

                Text(rowSubtitle)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, minHeight: 82, alignment: .leading)
        .contentShape(Rectangle())
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor.opacity(0.22) : Color.clear)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .stroke(isSelected ? Color.accentColor.opacity(0.65) : Color.primary.opacity(0.06), lineWidth: 1)
        }
    }

    private var rowSubtitle: String {
        let date = item.createdAt.formatted(date: .abbreviated, time: .shortened)
        let text = item.ocrText
            .split(whereSeparator: { $0.isNewline })
            .first
            .map(String.init) ?? ""

        if text.isEmpty {
            return date
        }
        return "\(date) - \(text)"
    }
}

struct PreviewPane: View {
    @EnvironmentObject private var appState: AppState
    let item: ScreenshotItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let item {
                ThumbnailView(url: item.url)
                    .frame(maxWidth: .infinity)
                    .frame(height: 280)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay {
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(.quaternary, lineWidth: 1)
                    }

                Text(item.filename)
                    .font(.headline)
                    .lineLimit(3)
                    .truncationMode(.middle)

                HStack {
                    Button {
                        appState.open(item)
                    } label: {
                        Label("Open", systemImage: "arrow.up.right.square")
                    }

                    Button {
                        appState.reveal(item)
                    } label: {
                        Label("Finder", systemImage: "folder")
                    }

                    Spacer()

                    Button(role: .destructive) {
                        appState.delete(item)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .help("Move to Trash")
                }

                Divider()

                LabeledContent("Size", value: "\(item.width)x\(item.height)")
                LabeledContent("Created", value: item.createdAt.formatted(date: .abbreviated, time: .shortened))

                Divider()

                Text("Recognized Text")
                    .font(.subheadline.weight(.semibold))
                ScrollView {
                    Text(item.ocrText.isEmpty ? "No text recognized yet." : item.ocrText)
                        .font(.system(.body, design: .rounded))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                Spacer()
                ContentUnavailableView("No Screenshot Selected", systemImage: "photo.on.rectangle")
                Spacer()
            }
        }
        .padding(18)
    }
}

struct ThumbnailView: View {
    let url: URL
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color.primary.opacity(0.06))

            if let image {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "photo")
                    .foregroundStyle(.secondary)
            }
        }
        .task(id: url) {
            image = await loadImage(url)
        }
    }

    private func loadImage(_ url: URL) async -> NSImage? {
        await Task.detached(priority: .utility) {
            NSImage(contentsOf: url)
        }.value
    }
}

struct VisualEffectBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .hudWindow
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}
