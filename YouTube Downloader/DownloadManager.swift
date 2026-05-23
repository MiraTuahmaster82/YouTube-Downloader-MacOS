import Foundation
import Combine

enum DownloadState: Equatable {
    case idle
    case downloading
    case success
    case failed(String)
}

@MainActor
class DownloadManager: ObservableObject {
    @Published var state: DownloadState = .idle
    @Published var progressLines: [String] = []
    @Published var downloadPath: String = ""

    private var process: Process?

    init() {
        downloadPath = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask)
            .first?.path ?? NSHomeDirectory()
    }

    // Locate yt-dlp: try hardcoded paths first, then ask the login shell
    private func ytDlpPath() -> String? {
        let candidates = [
            "/opt/homebrew/bin/yt-dlp",   // Apple Silicon Homebrew
            "/usr/local/bin/yt-dlp",       // Intel Homebrew
            "/usr/bin/yt-dlp",
            "/opt/local/bin/yt-dlp",       // MacPorts
        ]
        if let found = candidates.first(where: { FileManager.default.fileExists(atPath: $0) }) {
            return found
        }

        // Fallback: ask the user's login shell (picks up Homebrew PATH correctly)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
        proc.arguments = ["-l", "-c", "which yt-dlp"]
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()
        do {
            try proc.run()
            proc.waitUntilExit()
            let output = String(data: pipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if let path = output, !path.isEmpty, FileManager.default.fileExists(atPath: path) {
                return path
            }
        } catch {}

        return nil
    }

    func download(url: String, format: VideoFormat) {
        guard !url.trimmingCharacters(in: .whitespaces).isEmpty else {
            progressLines = ["❌ Please enter a URL."]
            state = .failed("Please enter a URL.")
            return
        }
        guard let ytdlp = ytDlpPath() else {
            progressLines = [
                "❌ yt-dlp not found.",
                "Install it via Homebrew:",
                "  brew install yt-dlp",
                "  brew install ffmpeg",
                "",
                "Searched:",
                "  /opt/homebrew/bin/yt-dlp",
                "  /usr/local/bin/yt-dlp",
                "  (and asked your login shell via `which yt-dlp`)",
            ]
            state = .failed("yt-dlp not found.")
            return
        }

        state = .downloading
        progressLines = ["▶ yt-dlp: \(ytdlp)", "▶ Saving to: \(downloadPath)", ""]

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: ytdlp)

        var args = [
            "--newline",
            "-o", (downloadPath as NSString).appendingPathComponent("%(title)s.%(ext)s"),
        ]

        switch format {
        case .bestVideo:
            args += ["-f", "bestvideo+bestaudio/best", "--merge-output-format", "mp4"]
        case .audioOnly:
            args += ["-f", "bestaudio", "-x", "--audio-format", "mp3"]
        case .best1080p:
            args += ["-f", "bestvideo[height<=1080]+bestaudio/best[height<=1080]", "--merge-output-format", "mp4"]
        case .best720p:
            args += ["-f", "bestvideo[height<=720]+bestaudio/best[height<=720]", "--merge-output-format", "mp4"]
        }

        args.append(url)
        proc.arguments = args

        // Give the subprocess a sane PATH so ffmpeg etc. can be found
        var env = ProcessInfo.processInfo.environment
        env["PATH"] = "/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:" + (env["PATH"] ?? "")
        proc.environment = env

        let pipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = errPipe

        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let line = String(data: data, encoding: .utf8) else { return }
            let trimmed = line.trimmingCharacters(in: .newlines)
            guard !trimmed.isEmpty else { return }
            Task { @MainActor [weak self] in
                self?.progressLines.append(trimmed)
                if let count = self?.progressLines.count, count > 200 {
                    self?.progressLines.removeFirst(count - 200)
                }
            }
        }

        errPipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            guard !data.isEmpty, let line = String(data: data, encoding: .utf8) else { return }
            let trimmed = line.trimmingCharacters(in: .newlines)
            guard !trimmed.isEmpty else { return }
            Task { @MainActor [weak self] in
                self?.progressLines.append("⚠️ \(trimmed)")
            }
        }

        proc.terminationHandler = { [weak self] p in
            Task { @MainActor [weak self] in
                pipe.fileHandleForReading.readabilityHandler = nil
                errPipe.fileHandleForReading.readabilityHandler = nil
                if p.terminationStatus == 0 {
                    self?.state = .success
                } else {
                    self?.state = .failed("yt-dlp exited with code \(p.terminationStatus).")
                }
            }
        }

        do {
            try proc.run()
            process = proc
        } catch {
            progressLines.append("❌ Failed to launch: \(error.localizedDescription)")
            progressLines.append("Fix: Target → Signing & Capabilities → remove App Sandbox")
            state = .failed(error.localizedDescription)
        }
    }

    func cancel() {
        process?.terminate()
        process = nil
        state = .idle
        progressLines = ["Cancelled."]
    }

    func reset() {
        process = nil
        state = .idle
        progressLines = []
    }
}

enum VideoFormat: String, CaseIterable, Identifiable {
    case bestVideo  = "Best Quality (MP4)"
    case best1080p  = "1080p (MP4)"
    case best720p   = "720p (MP4)"
    case audioOnly  = "Audio Only (MP3)"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .bestVideo: return "sparkles"
        case .best1080p: return "1.circle"
        case .best720p:  return "7.circle"
        case .audioOnly: return "music.note"
        }
    }
}
