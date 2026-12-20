import Darwin
import Foundation

/// 崩溃日志的文件句柄。必须是全局变量：信号处理函数要转成 C 函数指针，
/// 不能捕获任何上下文（包括类型上的静态属性）。
nonisolated(unsafe) private var crashLogFileDescriptor: Int32 = -1

private let crashLogFrameCount = 200

/// 构建标记：确认设备上跑的是哪一版诊断包。
let ehpandaBuildMarker = "ios26-fix2-nonisolated-stars"

/// Writes a signal-level crash backtrace into `Documents/Logs/crash-last.txt`.
///
/// This exists only for the Linux cross-built IPA: that build has no dSYM and no
/// way to symbolicate a report from the device, so the app records the faulting
/// thread itself. The file is appended across launches.
enum SignalCrashLogger {
    static func install() {
        let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let logs = documents.appendingPathComponent("Logs", isDirectory: true)
        try? FileManager.default.createDirectory(at: logs, withIntermediateDirectories: true)
        crashLogFileDescriptor = open(
            logs.appendingPathComponent("crash-last.txt").path,
            O_WRONLY | O_CREAT | O_APPEND,
            0o644
        )
        guard crashLogFileDescriptor >= 0 else { return }

        let stamp = ISO8601DateFormatter().string(from: Date())
        let header = "\n\n=== launch \(stamp) build=\(ehpandaBuildMarker) ===\n"
        header.withCString { _ = write(crashLogFileDescriptor, $0, strlen($0)) }

        for signo in [SIGABRT, SIGSEGV, SIGILL, SIGFPE, SIGBUS, SIGTRAP] {
            signal(signo) { received in
                var threadName = [CChar](repeating: 0, count: 64)
                pthread_getname_np(pthread_self(), &threadName, threadName.count)
                let banner = "\n=== crash: signal \(received) thread_main=\(pthread_main_np()) name=\(String(cString: threadName)) ===\n"
                banner.withCString { _ = write(crashLogFileDescriptor, $0, strlen($0)) }

                var frames = [UnsafeMutableRawPointer?](repeating: nil, count: crashLogFrameCount)
                let count = backtrace(&frames, Int32(crashLogFrameCount))
                backtrace_symbols_fd(&frames, count, crashLogFileDescriptor)
                signal(received, SIG_DFL)
                raise(received)
            }
        }
    }
}
