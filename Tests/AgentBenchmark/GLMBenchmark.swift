// GLM Benchmark Test - swift-builder capability assessment

import Foundation
import ArgumentParser

// MARK: - Task 1: Swift ArgumentParser 子命令骨架

/// 基准测试 CLI 根命令
struct BenchCLI: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "bench",
        abstract: "Benchmark CLI tool for network operations",
        subcommands: [Ping.self, Echo.self],
        defaultSubcommand: Ping.self
    )
}

/// Ping 子命令
struct Ping: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "ping",
        abstract: "Send ping requests to a host"
    )
    
    @Option(name: .long, help: "Target host to ping")
    var host: String = "localhost"
    
    @Option(name: .long, help: "Number of ping requests to send")
    var count: Int = 3
    
    func run() throws {
        print("Pinging \(host) x\(count)")
    }
}

/// Echo 子命令
struct Echo: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "echo",
        abstract: "Echo a message back"
    )
    
    @Argument(help: "Message to echo")
    var message: String
    
    func run() throws {
        print("Echo: \(message)")
    }
}

// MARK: - Task 2: POSIX Unix Domain Socket 客户端发送函数

/// Unix Domain Socket 客户端发送工具
enum SocketSender {
    
    /// 通过 Unix Domain Socket 发送数据
    /// - Parameters:
    ///   - data: 要发送的字符串数据
    ///   - socketPath: Unix Domain Socket 文件路径
    /// - Returns: 发送成功返回 true，失败返回 false
    static func send(data: String, to socketPath: String) -> Bool {
        // 1. 创建 AF_UNIX SOCK_STREAM socket
        let socketFD = Darwin.socket(AF_UNIX, SOCK_STREAM, 0)
        guard socketFD != -1 else {
            // socket 创建失败
            return false
        }
        
        // 确保在任何退出路径都关闭 socket
        defer {
            close(socketFD)
        }
        
        // 2. 构造 sockaddr_un
        var serverAddr = sockaddr_un()
        serverAddr.sun_family = sa_family_t(AF_UNIX)
        
        // 清空 sun_path
        _ = withUnsafeMutablePointer(to: &serverAddr.sun_path) { ptr in
            memset(ptr, 0, MemoryLayout.size(ofValue: serverAddr.sun_path))
        }
        
        // 将 socketPath 复制到 sun_path
        let pathBytes = socketPath.utf8CString
        guard pathBytes.count <= MemoryLayout.size(ofValue: serverAddr.sun_path) else {
            // 路径太长
            return false
        }
        
        _ = pathBytes.withUnsafeBufferPointer { buffer in
            memcpy(&serverAddr.sun_path, buffer.baseAddress, buffer.count)
        }
        
        // 3. connect 连接到服务端
        let connectResult = withUnsafePointer(to: &serverAddr) { addrPtr in
            addrPtr.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPtr in
                Darwin.connect(socketFD, sockaddrPtr, socklen_t(MemoryLayout<sockaddr_un>.size))
            }
        }
        
        guard connectResult == 0 else {
            // connect 失败
            return false
        }
        
        // 4. write 发送数据
        let dataToSend = data.utf8CString
        let bytesWritten = dataToSend.withUnsafeBufferPointer { buffer in
            guard let baseAddress = buffer.baseAddress else {
                return -1
            }
            return Darwin.write(socketFD, baseAddress, dataToSend.count)
        }
        
        guard bytesWritten == dataToSend.count else {
            // write 失败或部分写入
            return false
        }
        
        // 5. close 由 defer 处理
        return true
    }
}

// MARK: - 测试入口（可选）

/// 如果需要直接运行 CLI，取消下面的注释
// BenchCLI.main()
