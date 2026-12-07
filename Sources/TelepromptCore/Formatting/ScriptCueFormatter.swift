import Foundation

public enum InlineSegment: Equatable, Sendable {
    case text(String)
    case emphasis(String)
    case cue(String)
}

public enum ScriptBlock: Equatable, Sendable {
    case paragraph([InlineSegment])
    case divider
    case spacer
}

public enum ScriptCueFormatter {
    public static func parse(_ raw: String) -> [ScriptBlock] {
        guard !raw.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return []
        }

        let normalized = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        let lines = normalized.components(separatedBy: "\n")
        var blocks: [ScriptBlock] = []

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if blocks.last != .spacer {
                    blocks.append(.spacer)
                }
                continue
            }

            if isDivider(trimmed) {
                blocks.append(.divider)
                continue
            }

            let segments = parseInline(line)
            if !segments.isEmpty {
                blocks.append(.paragraph(segments))
            }
        }

        while blocks.first == .spacer {
            blocks.removeFirst()
        }
        while blocks.last == .spacer {
            blocks.removeLast()
        }

        return blocks
    }

    private static func isDivider(_ trimmedLine: String) -> Bool {
        guard trimmedLine.count >= 3 else { return false }
        let chars = Set(trimmedLine)
        return chars == ["-"] || chars == ["*"] || chars == ["_"]
    }

    private static func parseInline(_ line: String) -> [InlineSegment] {
        var segments: [InlineSegment] = []
        var buffer = ""
        var index = line.startIndex

        func flushBuffer() {
            if !buffer.isEmpty {
                if case let .text(previous) = segments.last {
                    segments[segments.count - 1] = .text(previous + buffer)
                } else {
                    segments.append(.text(buffer))
                }
                buffer = ""
            }
        }

        while index < line.endIndex {
            let char = line[index]

            if char == "[",
               let closeBracket = line[line.index(after: index)...].firstIndex(of: "]") {
                let innerStart = line.index(after: index)
                let content = String(line[innerStart..<closeBracket]).trimmingCharacters(in: .whitespaces)
                if !content.isEmpty {
                    flushBuffer()
                    segments.append(.cue(content))
                    index = line.index(after: closeBracket)
                    continue
                }
            }

            if char == "*",
               let next = line.index(index, offsetBy: 1, limitedBy: line.endIndex),
               next < line.endIndex,
               line[next] == "*" {
                let searchStart = line.index(after: next)
                if searchStart < line.endIndex,
                   let closeRange = line.range(of: "**", range: searchStart..<line.endIndex) {
                    let inner = String(line[searchStart..<closeRange.lowerBound])
                    if !inner.isEmpty {
                        flushBuffer()
                        segments.append(.emphasis(inner))
                        index = closeRange.upperBound
                        continue
                    }
                }
            }

            buffer.append(char)
            index = line.index(after: index)
        }

        flushBuffer()
        return segments
    }
}
