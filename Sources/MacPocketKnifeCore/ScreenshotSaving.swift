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

@preconcurrency import AppKit
@preconcurrency import Foundation

/// Redacted failure categories for saving a screenshot file: never contain paths or image content.
public enum ScreenshotSaveFailure: Error, Equatable, Sendable {
    case noImage
    case encodingFailed
    case folderUnavailable
    case writeFailed
}

/// Supplies the screenshot as PNG data (the app reads it from the pasteboard).
public protocol ScreenshotImageSource: Sendable {
    func pngData() -> Data?
}

/// Minimal file operations needed to store a screenshot; faked in tests.
public protocol ScreenshotFileStoring: Sendable {
    func createFolder(_ folder: URL) throws
    func exists(_ file: URL) -> Bool
    /// Must create the file with owner-only permissions and never replace an existing file.
    func write(_ data: Data, to file: URL) throws
}

public enum ScreenshotFiles {
    /// `Screenshot 2026-12-24 at 14.03.22.png`, `... -2.png` for collisions.
    public static func name(date: Date, timeZone: TimeZone = .current, collision: Int = 1) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.timeZone = timeZone
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let suffix = collision > 1 ? "-\(collision)" : ""
        return "Screenshot \(formatter.string(from: date))\(suffix).png"
    }

    public static func destination(date: Date, timeZone: TimeZone = .current, folder: URL, exists: (URL) -> Bool) -> URL {
        var collision = 1
        var file = folder.appendingPathComponent(name(date: date, timeZone: timeZone, collision: collision))
        while exists(file) {
            collision += 1
            file = folder.appendingPathComponent(name(date: date, timeZone: timeZone, collision: collision))
        }
        return file
    }
}

/// Where recordings and screenshots are saved, described for tooltips. Built from the same folder
/// setting the savers use, so the text cannot drift from the real location.
public enum SaveLocationText {
    public static func displayPath(_ folderPath: String) -> String {
        NSString(string: folderPath).abbreviatingWithTildeInPath
    }

    public static func screenshotTooltip(folderPath: String) -> String {
        "Select an area (Space switches to a window, Esc cancels). Copies it to the clipboard and saves a PNG in \(displayPath(folderPath))."
    }

    public static func recordingTooltip(folderPath: String) -> String {
        "Recordings are saved in \(displayPath(folderPath))."
    }
}

/// Saves the screenshot currently on the clipboard as a PNG in the recordings folder.
public struct ScreenshotSaver: Sendable {
    private let folder: URL
    private let source: any ScreenshotImageSource
    private let store: any ScreenshotFileStoring
    private let now: @Sendable () -> Date

    public init(folderPath: String,
                source: any ScreenshotImageSource,
                store: any ScreenshotFileStoring = POSIXScreenshotFileStore(),
                now: @escaping @Sendable () -> Date = { Date() }) {
        self.folder = URL(fileURLWithPath: folderPath, isDirectory: true)
        self.source = source
        self.store = store
        self.now = now
    }

    public func save() -> Result<URL, ScreenshotSaveFailure> {
        guard let data = source.pngData() else { return .failure(.noImage) }
        do { try store.createFolder(folder) } catch { return .failure(.folderUnavailable) }
        let file = ScreenshotFiles.destination(date: now(), folder: folder, exists: { store.exists($0) })
        do { try store.write(data, to: file) } catch { return .failure(.writeFailed) }
        return .success(file)
    }
}

/// Reads the image from a pasteboard and encodes it as PNG.
public struct PasteboardScreenshotSource: ScreenshotImageSource, @unchecked Sendable {
    private let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) { self.pasteboard = pasteboard }

    public func pngData() -> Data? {
        if let png = pasteboard.data(forType: .png), !png.isEmpty { return png }
        guard let tiff = pasteboard.data(forType: .tiff),
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}

/// Writes a temporary 0600 file, then moves it into place without replacing an existing file.
public struct POSIXScreenshotFileStore: ScreenshotFileStoring {
    public init() {}

    public func createFolder(_ folder: URL) throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    public func exists(_ file: URL) -> Bool { FileManager.default.fileExists(atPath: file.path) }

    public func write(_ data: Data, to file: URL) throws {
        let temporary = file.deletingLastPathComponent().appendingPathComponent(".Screenshot-\(UUID().uuidString).png")
        let descriptor = Darwin.open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0o600)
        guard descriptor >= 0 else { throw CocoaError(.fileWriteUnknown) }
        var succeeded = false
        defer {
            Darwin.close(descriptor)
            if !succeeded { unlink(temporary.path) }
        }
        guard fchmod(descriptor, 0o600) == 0 else { throw CocoaError(.fileWriteUnknown) }
        try data.withUnsafeBytes { (buffer: UnsafeRawBufferPointer) in
            var offset = 0
            while offset < buffer.count {
                let written = Darwin.write(descriptor, buffer.baseAddress! + offset, buffer.count - offset)
                guard written > 0 else { throw CocoaError(.fileWriteUnknown) }
                offset += written
            }
        }
        guard fsync(descriptor) == 0 else { throw CocoaError(.fileWriteUnknown) }
        guard renamex_np(temporary.path, file.path, UInt32(RENAME_EXCL)) == 0 else { throw CocoaError(.fileWriteUnknown) }
        succeeded = true
    }
}
