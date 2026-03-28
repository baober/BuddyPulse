import XCTest
@testable import BPCLICore
@testable import BPShared

final class SocketClientTests: XCTestCase {

    func testConnectToNonexistentSocket() {
        let path = "/tmp/buddypulse-test-nonexistent-\(UUID().uuidString).sock"
        let result = SocketClient.send(
            message: .register(agent: "test", name: nil, session: nil, model: nil, timestamp: 0),
            to: path
        )
        XCTAssertFalse(result, "Should return false when socket doesn't exist")
    }

    func testSendAndReceiveViaLoopback() throws {
        let path = "/tmp/buddypulse-test-\(UUID().uuidString).sock"
        defer { try? FileManager.default.removeItem(atPath: path) }

        let received = expectation(description: "message received")
        var receivedLine: String?

        let serverFD = socket(AF_UNIX, SOCK_STREAM, 0)
        XCTAssertGreaterThan(serverFD, 0)

        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutablePointer(to: &addr.sun_path.0) { ptr in
            path.withCString { cstr in
                _ = strcpy(ptr, cstr)
            }
        }
        let bindResult = withUnsafePointer(to: &addr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockPtr in
                Darwin.bind(serverFD, sockPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        XCTAssertEqual(bindResult, 0)
        listen(serverFD, 1)

        DispatchQueue.global().async {
            let clientFD = accept(serverFD, nil, nil)
            if clientFD > 0 {
                var buffer = [UInt8](repeating: 0, count: 4096)
                let n = read(clientFD, &buffer, buffer.count)
                if n > 0 {
                    receivedLine = String(bytes: buffer[0..<n], encoding: .utf8)
                }
                close(clientFD)
            }
            close(serverFD)
            received.fulfill()
        }

        usleep(50_000)

        let msg = SocketMessage.register(agent: "loopback-test", name: "test", session: nil, model: nil, timestamp: 12345)
        let success = SocketClient.send(message: msg, to: path)
        XCTAssertTrue(success)

        wait(for: [received], timeout: 5)
        XCTAssertNotNil(receivedLine)
        XCTAssertTrue(receivedLine!.contains("loopback-test"))
        XCTAssertTrue(receivedLine!.hasSuffix("\n"))
    }
}
