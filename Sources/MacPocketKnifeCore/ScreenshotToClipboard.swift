// Copyright 2026 Francisco Perdigon Romero and contributors
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

@preconcurrency import Foundation

/// Errors a process runner reports to `ScreenshotToClipboard`.
public enum ScreenshotRunError: Error, Equatable, Sendable {
    case timedOut
}

/// Runs a process and returns its exit status. Implementations must not capture output.
public protocol ScreenshotProcessRunning: Sendable {
    func run(_ executable: String, arguments: [String], timeout: TimeInterval) throws -> Int32
}

/// Redacted failure categories: never contain paths, output or image content.
public enum ScreenshotFailure: Equatable, Sendable {
    case launchFailed
    case timedOut
    case captureFailed
}

public enum ScreenshotResult: Equatable, Sendable {
    case copied
    case copiedAndSaved
    case copiedButNotSaved(ScreenshotSaveFailure)
    case cancelled
    case failed(ScreenshotFailure)
}

/// Captures an interactive screenshot straight into the clipboard with the system `screencapture` tool.
/// With a `ScreenshotSaver` the copied image is also saved as a PNG; without one nothing is written
/// to disk. The image is never logged.
public struct ScreenshotToClipboard: Sendable {
    public static let executable = "/usr/sbin/screencapture"
    public static let defaultTimeout: TimeInterval = 120

    private let runner: any ScreenshotProcessRunning
    private let clipboardChangeCount: @Sendable () -> Int
    private let timeout: TimeInterval
    private let saver: ScreenshotSaver?

    public init(runner: any ScreenshotProcessRunning = ScreenshotProcessRunner(),
                clipboardChangeCount: @escaping @Sendable () -> Int,
                saver: ScreenshotSaver? = nil,
                timeout: TimeInterval = ScreenshotToClipboard.defaultTimeout) {
        self.saver = saver
        self.runner = runner
        self.clipboardChangeCount = clipboardChangeCount
        self.timeout = timeout
    }

    /// `-c` sends the image to the clipboard, `-i` starts the native interactive selection
    /// (Space toggles window capture, Esc cancels).
    public static func arguments() -> [String] { ["-c", "-i"] }

    /// Blocks until the user finishes or cancels the selection; call it off the main thread.
    public func capture() -> ScreenshotResult {
        let before = clipboardChangeCount()
        let status: Int32
        do {
            status = try runner.run(Self.executable, arguments: Self.arguments(), timeout: timeout)
        } catch let error as ScreenshotRunError {
            return .failed(error == .timedOut ? .timedOut : .captureFailed)
        } catch {
            return .failed(.launchFailed)
        }
        let changed = clipboardChangeCount() != before
        if status != 0 { return changed ? saveCopied() : .failed(.captureFailed) }
        // screencapture exits 0 on Esc too; an untouched clipboard means the user cancelled.
        return changed ? saveCopied() : .cancelled
    }

    private func saveCopied() -> ScreenshotResult {
        guard let saver else { return .copied }
        switch saver.save() {
        case .success: return .copiedAndSaved
        case .failure(let failure): return .copiedButNotSaved(failure)
        }
    }
}

public struct ScreenshotProcessRunner: ScreenshotProcessRunning {
    public init() {}

    public func run(_ executable: String, arguments: [String], timeout: TimeInterval) throws -> Int32 {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        try process.run()
        guard finished.wait(timeout: .now() + timeout) == .success else {
            process.terminate()
            if finished.wait(timeout: .now() + 1) == .timedOut {
                kill(process.processIdentifier, SIGKILL)
                _ = finished.wait(timeout: .now() + 1)
            }
            throw ScreenshotRunError.timedOut
        }
        return process.terminationStatus
    }
}
