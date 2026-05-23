import SwiftUI

struct ContentView: View {
    @StateObject private var manager = DownloadManager()
    @State private var urlText = ""
    @State private var selectedFormat: VideoFormat = .bestVideo
    @FocusState private var urlFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // ── Header ──────────────────────────────────────────────
            HStack(spacing: 10) {
                Image(systemName: "arrow.down.circle.fill")
                    .font(.system(size: 28, weight: .semibold))
                    .foregroundStyle(.red)
                Text("YT Downloader")
                    .font(.system(size: 20, weight: .bold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 20)
            .padding(.bottom, 16)

            Divider()

            // ── Input area ──────────────────────────────────────────
            VStack(alignment: .leading, spacing: 12) {

                // URL Field
                VStack(alignment: .leading, spacing: 6) {
                    Label("YouTube URL", systemImage: "link")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        TextField("https://www.youtube.com/watch?v=…", text: $urlText)
                            .textFieldStyle(.plain)
                            .font(.system(size: 13))
                            .focused($urlFocused)
                            .disabled(manager.state == .downloading)
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(.textBackgroundColor))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(urlFocused ? Color.accentColor : Color(.separatorColor), lineWidth: 1)
                                    )
                            )
                            .onSubmit { startDownload() }

                        if !urlText.isEmpty {
                            Button {
                                urlText = ""
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.plain)
                            .disabled(manager.state == .downloading)
                        }

                        Button("Paste") {
                            if let str = NSPasteboard.general.string(forType: .string) {
                                urlText = str
                            }
                        }
                        .controlSize(.small)
                        .disabled(manager.state == .downloading)
                    }
                }

                // Format Picker
                VStack(alignment: .leading, spacing: 6) {
                    Label("Format", systemImage: "film.stack")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    Picker("", selection: $selectedFormat) {
                        ForEach(VideoFormat.allCases) { fmt in
                            Label(fmt.rawValue, systemImage: fmt.icon).tag(fmt)
                        }
                    }
                    .pickerStyle(.segmented)
                    .disabled(manager.state == .downloading)
                    .labelsHidden()
                }

                // Save Path
                VStack(alignment: .leading, spacing: 6) {
                    Label("Save to", systemImage: "folder")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        Text(manager.downloadPath)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(.textBackgroundColor))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(Color(.separatorColor), lineWidth: 1)
                                    )
                            )

                        Button("Browse…") { pickFolder() }
                            .controlSize(.small)
                            .disabled(manager.state == .downloading)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            Divider()

            // ── Log / Progress ──────────────────────────────────────
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        if manager.progressLines.isEmpty {
                            Text("Output will appear here…")
                                .foregroundStyle(.tertiary)
                                .font(.system(size: 12, design: .monospaced))
                                .padding(.vertical, 4)
                        } else {
                            ForEach(Array(manager.progressLines.enumerated()), id: \.offset) { idx, line in
                                Text(line)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundStyle(line.hasPrefix("⚠️") ? .orange : .primary)
                                    .textSelection(.enabled)
                                    .id(idx)
                            }
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 160)
                .background(Color(.underPageBackgroundColor))
                .onChange(of: manager.progressLines.count) { _, count in
                    withAnimation { proxy.scrollTo(count - 1, anchor: .bottom) }
                }
            }

            Divider()

            // ── Bottom Bar ──────────────────────────────────────────
            HStack(spacing: 12) {
                // Status badge
                statusBadge

                Spacer()

                if manager.state == .downloading {
                    Button("Cancel") { manager.cancel() }
                        .buttonStyle(.plain)
                        .foregroundStyle(.red)
                } else {
                    Button("Reset") { manager.reset(); urlText = "" }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                        .disabled(manager.progressLines.isEmpty && urlText.isEmpty)
                }

                Button(action: startDownload) {
                    HStack(spacing: 6) {
                        if manager.state == .downloading {
                            ProgressView()
                                .controlSize(.small)
                                .scaleEffect(0.8)
                        } else {
                            Image(systemName: "arrow.down.circle.fill")
                        }
                        Text(manager.state == .downloading ? "Downloading…" : "Download")
                    }
                    .frame(minWidth: 130)
                }
                .keyboardShortcut(.return, modifiers: .command)
                .controlSize(.large)
                .buttonStyle(.borderedProminent)
                .disabled(manager.state == .downloading || urlText.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(width: 560)
        .onAppear { urlFocused = true }
    }

    // MARK: - Helpers

    @ViewBuilder
    private var statusBadge: some View {
        switch manager.state {
        case .idle:
            Label("Ready", systemImage: "circle.fill")
                .foregroundStyle(.secondary)
                .font(.caption)
        case .downloading:
            Label("Downloading", systemImage: "arrow.down.circle")
                .foregroundStyle(.blue)
                .font(.caption)
        case .success:
            Label("Done!", systemImage: "checkmark.circle.fill")
                .foregroundStyle(.green)
                .font(.caption)
        case .failed(let msg):
            Label("Error", systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(.red)
                .font(.caption)
                .help(msg)
        }
    }

    private func startDownload() {
        guard manager.state != .downloading else { return }
        manager.reset()
        manager.download(url: urlText.trimmingCharacters(in: .whitespaces), format: selectedFormat)
    }

    private func pickFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Folder"
        if panel.runModal() == .OK, let url = panel.url {
            manager.downloadPath = url.path
        }
    }
}

#Preview {
    ContentView()
}
