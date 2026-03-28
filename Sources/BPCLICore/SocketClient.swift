import Foundation
import BPShared

/// Sends SocketMessage to the BuddyPulse app over Unix Domain Socket.
public enum SocketClient {

    /// Send a message to the given socket path. Returns true on success.
    @discardableResult
    public static func send(message: SocketMessage, to path: String) -> Bool {
        // Check socket exists
        guard FileManager.default.fileExists(atPath: path) else {
            return false
        }

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return false }
        defer { close(fd) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutablePointer(to: &addr.sun_path.0) { ptr in
            path.withCString { cstr in
                _ = strcpy(ptr, cstr)
            }
        }

        let connectResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connectResult == 0 else { return false }

        do {
            let line = try message.toJSONLine()
            let data = Array(line.utf8)
            let written = write(fd, data, data.count)
            return written == data.count
        } catch {
            return false
        }
    }

    /// Send a message and read the response. Returns the response string on success, nil on failure.
    public static func sendAndReceive(message: SocketMessage, to path: String) -> String? {
        // Check socket exists
        guard FileManager.default.fileExists(atPath: path) else {
            return nil
        }

        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutablePointer(to: &addr.sun_path.0) { ptr in
            path.withCString { cstr in
                _ = strcpy(ptr, cstr)
            }
        }

        let connectResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                connect(fd, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        guard connectResult == 0 else { return nil }

        do {
            // Send the message
            let line = try message.toJSONLine()
            let sendData = Array(line.utf8)
            let written = write(fd, sendData, sendData.count)
            guard written == sendData.count else { return nil }

            // Signal done writing
            shutdown(fd, SHUT_WR)

            // Read response
            var buffer = [UInt8](repeating: 0, count: 8192)
            let bytesRead = read(fd, &buffer, buffer.count)
            guard bytesRead > 0 else { return nil }

            return String(bytes: buffer[0..<bytesRead], encoding: .utf8)
        } catch {
            return nil
        }
    }
}
