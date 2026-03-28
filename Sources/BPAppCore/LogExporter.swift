import Foundation

/// Export format for history logs.
public enum ExportFormat {
    case json
    case markdown
}

/// Formats HistoryEvent arrays into exportable strings.
public enum LogExporter {
    /// Export events in the specified format.
    public static func export(events: [HistoryEvent], format: ExportFormat) -> String {
        switch format {
        case .json:
            return exportJSON(events: events)
        case .markdown:
            return exportMarkdown(events: events)
        }
    }

    // MARK: - JSON Export

    private static func exportJSON(events: [HistoryEvent]) -> String {
        let formatter = ISO8601DateFormatter()
        var items: [[String: Any]] = []
        for event in events {
            var dict: [String: Any] = [
                "agent": event.agent,
                "state": event.state,
                "timestamp": formatter.string(from: Date(timeIntervalSince1970: TimeInterval(event.timestamp)))
            ]
            if let message = event.message {
                dict["message"] = message
            }
            items.append(dict)
        }
        guard let data = try? JSONSerialization.data(withJSONObject: items, options: [.prettyPrinted, .sortedKeys]),
              let str = String(data: data, encoding: .utf8) else {
            return "[]"
        }
        return str
    }

    // MARK: - Markdown Export

    private static func exportMarkdown(events: [HistoryEvent]) -> String {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm:ss"

        var lines: [String] = []
        lines.append("# BuddyPulse 日志导出")
        lines.append("导出时间: \(dateFormatter.string(from: Date()))")
        lines.append("")

        if events.isEmpty {
            lines.append("无记录")
            return lines.joined(separator: "\n")
        }

        // Group by agent
        var grouped: [String: [HistoryEvent]] = [:]
        var agentOrder: [String] = []
        for event in events {
            if grouped[event.agent] == nil {
                agentOrder.append(event.agent)
                grouped[event.agent] = []
            }
            grouped[event.agent]?.append(event)
        }

        for agent in agentOrder {
            guard let agentEvents = grouped[agent] else { continue }
            lines.append("## \(agent)")
            lines.append("")
            lines.append("| 时间 | 状态 | 描述 |")
            lines.append("|------|------|------|")
            for event in agentEvents {
                let time = timeFormatter.string(from: Date(timeIntervalSince1970: TimeInterval(event.timestamp)))
                let message = event.message ?? ""
                lines.append("| \(time) | \(event.state) | \(message) |")
            }
            lines.append("")
        }

        return lines.joined(separator: "\n")
    }
}
