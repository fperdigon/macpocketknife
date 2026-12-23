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

import Foundation
import Testing
@testable import MacPocketKnifeCore

private struct StubRunner: ScreenshotProcessRunning {
    let outcome: @Sendable () throws -> Int32
    func run(_ executable: String, arguments: [String], timeout: TimeInterval) throws -> Int32 { try outcome() }
}

private final class Counter: @unchecked Sendable {
    private let lock = NSLock()
    private var value = 0
    func bump() { lock.lock(); value += 1; lock.unlock() }
    var current: Int { lock.lock(); defer { lock.unlock() }; return value }
}

private struct Boom: Error {}

private func makeCapture(status: Int32 = 0, changes: Bool, error: (any Error)? = nil) -> ScreenshotToClipboard {
    let counter = Counter()
    let runner = StubRunner {
        if let error { throw error }
        if changes { counter.bump() }
        return status
    }
    return ScreenshotToClipboard(runner: runner, clipboardChangeCount: { counter.current })
}

@Suite struct ScreenshotToClipboardTests {
    @Test func buildsInteractiveClipboardArguments() {
        #expect(ScreenshotToClipboard.arguments() == ["-c", "-i"])
        #expect(ScreenshotToClipboard.executable == "/usr/sbin/screencapture")
    }

    @Test func copiedWhenClipboardChanges() {
        #expect(makeCapture(changes: true).capture() == .copied)
    }

    @Test func cancelledWhenExitZeroAndClipboardUntouched() {
        #expect(makeCapture(changes: false).capture() == .cancelled)
    }

    @Test func failedOnNonZeroExitWithoutClipboardChange() {
        #expect(makeCapture(status: 1, changes: false).capture() == .failed(.captureFailed))
    }

    @Test func copiedEvenWithNonZeroExitWhenClipboardChanged() {
        #expect(makeCapture(status: 1, changes: true).capture() == .copied)
    }

    @Test func timeoutIsReported() {
        #expect(makeCapture(changes: false, error: ScreenshotRunError.timedOut).capture() == .failed(.timedOut))
    }

    @Test func runnerThrowingIsLaunchFailure() {
        #expect(makeCapture(changes: false, error: Boom()).capture() == .failed(.launchFailed))
    }

    @Test func realRunnerReturnsExitStatus() throws {
        let runner = ScreenshotProcessRunner()
        #expect(try runner.run("/usr/bin/true", arguments: [], timeout: 10) == 0)
        #expect(try runner.run("/usr/bin/false", arguments: [], timeout: 10) != 0)
    }

    @Test func realRunnerTimesOutHungChild() {
        let runner = ScreenshotProcessRunner()
        #expect(throws: ScreenshotRunError.timedOut) {
            try runner.run("/bin/sleep", arguments: ["30"], timeout: 0.3)
        }
    }

    @Test func realRunnerThrowsWhenExecutableMissing() {
        #expect(throws: (any Error).self) {
            try ScreenshotProcessRunner().run("/nonexistent/tool", arguments: [], timeout: 1)
        }
    }
}
