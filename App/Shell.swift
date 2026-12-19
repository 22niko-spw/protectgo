import Foundation

struct CommandResult {
    let status: Int32
    let output: String
    var ok: Bool { status == 0 }
}

private final class OutputBox: @unchecked Sendable { var data = Data() }

/// Runs a tool by absolute path with an argument list: no shell, so nothing to escape.
/// Errors are left out of the output unless asked for, so that a warning is never read as data.
func run(_ path: String, _ args: [String], timeout: TimeInterval = 10, includeErrors: Bool = false) -> CommandResult {
    let process = Process()
    process.executableURL = URL(fileURLWithPath: path)
    process.arguments = args
    // Nothing inherited: variables such as DOCKER_HOST or GIT_DIR would redirect the checks.
    process.environment = [
        "HOME": SharedState.realHome.path,
        "PATH": "/usr/bin:/bin:/usr/sbin:/sbin",
        "LC_ALL": "C",
        "GIT_TERMINAL_PROMPT": "0",
        "GIT_OPTIONAL_LOCKS": "0",
        "GIT_NO_LAZY_FETCH": "1",
    ]
    let pipe = Pipe()
    process.standardOutput = pipe
    process.standardError = includeErrors ? pipe : FileHandle.nullDevice
    process.standardInput = FileHandle.nullDevice
    do { try process.run() } catch { return CommandResult(status: -1, output: "") }

    let box = OutputBox()
    let reader = DispatchGroup()
    reader.enter()
    DispatchQueue.global().async {
        box.data = pipe.fileHandleForReading.readDataToEndOfFile()
        reader.leave()
    }
    let killer = DispatchWorkItem { if process.isRunning { kill(process.processIdentifier, SIGKILL) } }
    DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: killer)
    process.waitUntilExit()
    killer.cancel()
    // A child left behind can keep the pipe open: give up rather than wait for it.
    guard reader.wait(timeout: .now() + 1) == .success else { return CommandResult(status: -1, output: "") }
    return CommandResult(status: process.terminationStatus, output: String(decoding: box.data, as: UTF8.self))
}
