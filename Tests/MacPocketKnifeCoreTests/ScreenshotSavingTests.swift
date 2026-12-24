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

import AppKit
import Foundation
import Testing
@testable import MacPocketKnifeCore

private struct FixedSource: ScreenshotImageSource {
    let data: Data?
    func pngData() -> Data? { data }
}

private final class FakeStore: ScreenshotFileStoring, @unchecked Sendable {
    var files: [URL: Data] = [:]
    var folders: [URL] = []
    var failFolder = false
    var failWrite = false
    private let lock = NSLock()
    func createFolder(_ folder: URL) throws {
        if failFolder { throw CocoaError(.fileWriteNoPermission) }
        lock.lock(); folders.append(folder); lock.unlock()
    }
    func exists(_ file: URL) -> Bool { lock.lock(); defer { lock.unlock() }; return files[file] != nil }
    func write(_ data: Data, to file: URL) throws {
        if failWrite { throw CocoaError(.fileWriteUnknown) }
        lock.lock(); files[file] = data; lock.unlock()
    }
}

private final class Clipboard: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func bump() { lock.lock(); value += 1; lock.unlock() }
    var current: Int { lock.lock(); defer { lock.unlock() }; return value }
}

private struct ClipboardRunner: ScreenshotProcessRunning {
    let clipboard: Clipboard
    let changes: Bool
    func run(_ executable: String, arguments: [String], timeout: TimeInterval) throws -> Int32 {
        if changes { clipboard.bump() }
        return 0
    }
}

private let fixedDate = Date(timeIntervalSince1970: 0)
private let png = Data([0x89, 0x50, 0x4E, 0x47])

private func makeSaverCapture(store: FakeStore, data: Data? = png, changes: Bool = true) -> ScreenshotToClipboard {
    let clipboard = Clipboard()
    let saver = ScreenshotSaver(folderPath: "/tmp/mpk-fake", source: FixedSource(data: data), store: store, now: { fixedDate })
    return ScreenshotToClipboard(runner: ClipboardRunner(clipboard: clipboard, changes: changes),
                                 clipboardChangeCount: { clipboard.current }, saver: saver)
}

@Suite struct ScreenshotSavingTests {
    @Test func namesUseLocalTimestampAndCollisionSuffix() {
        let zone = TimeZone(secondsFromGMT: 0)!
        #expect(ScreenshotFiles.name(date: fixedDate, timeZone: zone) == "Screenshot 1970-01-01 at 00.00.00.png")
        #expect(ScreenshotFiles.name(date: fixedDate, timeZone: zone, collision: 3) == "Screenshot 1970-01-01 at 00.00.00-3.png")
    }

    @Test func collisionsGetIncreasingSuffixes() {
        let folder = URL(fileURLWithPath: "/tmp/x", isDirectory: true)
        let zone = TimeZone(secondsFromGMT: 0)!
        var taken: Set<URL> = []
        var names: [String] = []
        for _ in 0..<3 {
            let file = ScreenshotFiles.destination(date: fixedDate, timeZone: zone, folder: folder, exists: { taken.contains($0) })
            taken.insert(file)
            names.append(file.lastPathComponent)
        }
        #expect(names == ["Screenshot 1970-01-01 at 00.00.00.png",
                          "Screenshot 1970-01-01 at 00.00.00-2.png",
                          "Screenshot 1970-01-01 at 00.00.00-3.png"])
    }

    @Test func copiedAndSavedWritesPNG() {
        let store = FakeStore()
        #expect(makeSaverCapture(store: store).capture() == .copiedAndSaved)
        #expect(store.files.count == 1)
        #expect(store.files.values.first == png)
        #expect(store.folders.first?.path == "/tmp/mpk-fake")
    }

    @Test func saveFailureKeepsClipboardResult() {
        let store = FakeStore()
        store.failWrite = true
        #expect(makeSaverCapture(store: store).capture() == .copiedButNotSaved(.writeFailed))
        store.failFolder = true
        #expect(makeSaverCapture(store: store).capture() == .copiedButNotSaved(.folderUnavailable))
        #expect(makeSaverCapture(store: FakeStore(), data: nil).capture() == .copiedButNotSaved(.noImage))
    }

    @Test func cancelWritesNothing() {
        let store = FakeStore()
        #expect(makeSaverCapture(store: store, changes: false).capture() == .cancelled)
        #expect(store.files.isEmpty)
        #expect(store.folders.isEmpty)
    }

    @Test func realStoreWritesOwnerOnlyAndNeverOverwrites() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("mpk-shot-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = POSIXScreenshotFileStore()
        try store.createFolder(folder)
        let file = folder.appendingPathComponent("a.png")
        try store.write(png, to: file)
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o600)
        #expect(try Data(contentsOf: file) == png)
        #expect(store.exists(file))
        #expect(throws: (any Error).self) { try store.write(Data([1]), to: file) }
        #expect(try Data(contentsOf: file) == png)
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: folder.path)
        #expect(leftovers == ["a.png"])
        #expect(throws: (any Error).self) { try store.write(png, to: folder.appendingPathComponent("missing/b.png")) }
    }

    @Test func screenshotsCoexistWithRecordingsNames() {
        // Screenshots never use the recorder prefixes or extensions, so recorder logic cannot match them.
        let name = ScreenshotFiles.name(date: fixedDate)
        #expect(!name.hasPrefix("Screen ") && !name.hasPrefix("Audio ") && !name.hasPrefix(".Recording-"))
        #expect(name.hasSuffix(".png"))
    }

    @Test func pasteboardSourceReadsPNGAndTIFF() throws {
        let board = NSPasteboard(name: NSPasteboard.Name("mpk-test-\(UUID().uuidString)"))
        defer { board.releaseGlobally() }
        let source = PasteboardScreenshotSource(pasteboard: board)
        board.clearContents()
        #expect(source.pngData() == nil)
        board.setData(png, forType: .png)
        #expect(source.pngData() == png)
        let image = NSImage(size: NSSize(width: 4, height: 4), flipped: false) { rect in
            NSColor.red.setFill(); rect.fill(); return true
        }
        board.clearContents()
        board.setData(image.tiffRepresentation ?? Data(), forType: .tiff)
        let encoded = try #require(source.pngData())
        #expect(encoded.prefix(4) == Data([0x89, 0x50, 0x4E, 0x47]))
        board.clearContents()
        board.setData(Data([1, 2, 3]), forType: .tiff)
        #expect(source.pngData() == nil)
    }

    @Test func tooltipsUseTildeAbbreviatedFolder() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let folder = home + "/Movies/MacPocketKnife"
        #expect(SaveLocationText.displayPath(folder) == "~/Movies/MacPocketKnife")
        #expect(SaveLocationText.displayPath("/Volumes/Disk/Shots") == "/Volumes/Disk/Shots")
        #expect(SaveLocationText.screenshotTooltip(folderPath: folder).contains("Esc cancels"))
        #expect(SaveLocationText.screenshotTooltip(folderPath: folder).contains("saves a PNG in ~/Movies/MacPocketKnife."))
        #expect(SaveLocationText.recordingTooltip(folderPath: folder) == "Recordings are saved in ~/Movies/MacPocketKnife.")
        #expect(SaveLocationText.recordingTooltip(folderPath: ScreenRecordingFiles.defaultFolder).contains("~/Movies/MacPocketKnife"))
    }
}
