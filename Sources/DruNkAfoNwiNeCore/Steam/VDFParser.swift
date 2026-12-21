import Foundation

public enum VDFValue: Equatable, Sendable {
    case string(String)
    case object([String: VDFValue])

    public var stringValue: String? {
        if case .string(let value) = self { return value }
        return nil
    }

    public var objectValue: [String: VDFValue]? {
        if case .object(let dict) = self { return dict }
        return nil
    }

    public subscript(key: String) -> VDFValue? {
        guard case .object(let dict) = self else { return nil }
        return dict[key]
    }
}

public enum VDFParserError: LocalizedError, Equatable, Sendable {
    case unexpectedToken(String)
    case unterminatedString
    case unterminatedObject
    case expectedValue(forKey: String)

    public var errorDescription: String? {
        switch self {
        case .unexpectedToken(let token):
            return "Unexpected VDF token: \(token)"
        case .unterminatedString:
            return "Unterminated quoted string in VDF/ACF file."
        case .unterminatedObject:
            return "Unterminated object block in VDF/ACF file."
        case .expectedValue(let key):
            return "Expected value for VDF key '\(key)'."
        }
    }
}

/// Complete recursive-descent parser for Valve KeyValues (`.vdf` / `.acf`) files.
public struct VDFParser: Sendable {
    public init() {}

    public func parse(_ input: String) throws -> [String: VDFValue] {
        var tokenizer = Tokenizer(input: input)
        return try parseObject(tokenizer: &tokenizer, expectClosingBrace: false)
    }

    public func parseSteamGame(fromACF acfContent: String, manifestURL: URL? = nil) throws -> SteamGame? {
        let root = try parse(acfContent)
        guard let appState = root["AppState"]?.objectValue ?? root["appstate"]?.objectValue else {
            return nil
        }

        // Case-insensitive lookup for ACF fields.
        func field(_ target: String) -> String? {
            for (key, value) in appState where key.caseInsensitiveCompare(target) == .orderedSame {
                return value.stringValue
            }
            return nil
        }

        guard let appID = field("appid"), !appID.isEmpty,
              let name = field("name"), !name.isEmpty else {
            return nil
        }

        let installDir = field("installdir") ?? name
        let sizeOnDisk = Int64(field("SizeOnDisk") ?? "0") ?? 0
        let stateFlags = Int(field("StateFlags") ?? "0") ?? 0
        let lastUpdated: Date? = field("LastUpdated")
            .flatMap(TimeInterval.init)
            .map { Date(timeIntervalSince1970: $0) }

        return SteamGame(
            appID: appID,
            name: name,
            installDir: installDir,
            sizeOnDiskBytes: sizeOnDisk,
            stateFlags: stateFlags,
            lastUpdated: lastUpdated,
            manifestURL: manifestURL
        )
    }

    private func parseObject(tokenizer: inout Tokenizer, expectClosingBrace: Bool) throws -> [String: VDFValue] {
        var result: [String: VDFValue] = [:]

        while let token = try tokenizer.nextToken() {
            switch token {
            case .rightBrace:
                guard expectClosingBrace else {
                    throw VDFParserError.unexpectedToken("}")
                }
                return result
            case .leftBrace:
                throw VDFParserError.unexpectedToken("{")
            case .string(let key):
                guard let valueToken = try tokenizer.nextToken() else {
                    throw VDFParserError.expectedValue(forKey: key)
                }
                switch valueToken {
                case .string(let value):
                    result[key] = .string(value)
                case .leftBrace:
                    result[key] = .object(try parseObject(tokenizer: &tokenizer, expectClosingBrace: true))
                case .rightBrace:
                    throw VDFParserError.unexpectedToken("}")
                }
            }
        }

        if expectClosingBrace {
            throw VDFParserError.unterminatedObject
        }
        return result
    }

    // MARK: - Tokenizer

    private enum Token: Equatable {
        case string(String)
        case leftBrace
        case rightBrace
    }

    private struct Tokenizer {
        private let characters: [Character]
        private var index: Int = 0

        init(input: String) {
            self.characters = Array(input)
        }

        mutating func nextToken() throws -> Token? {
            skipWhitespaceAndComments()
            guard index < characters.count else { return nil }

            let ch = characters[index]
            switch ch {
            case "{":
                index += 1
                return .leftBrace
            case "}":
                index += 1
                return .rightBrace
            case "\"":
                return .string(try readQuotedString())
            default:
                return .string(readBareString())
            }
        }

        private mutating func skipWhitespaceAndComments() {
            while index < characters.count {
                let ch = characters[index]
                if ch.isWhitespace {
                    index += 1
                } else if ch == "/", index + 1 < characters.count, characters[index + 1] == "/" {
                    index += 2
                    while index < characters.count, characters[index] != "\n" {
                        index += 1
                    }
                } else {
                    break
                }
            }
        }

        private mutating func readQuotedString() throws -> String {
            index += 1 // skip opening quote
            var output = ""
            while index < characters.count {
                let ch = characters[index]
                if ch == "\\" && index + 1 < characters.count {
                    let next = characters[index + 1]
                    switch next {
                    case "n": output.append("\n")
                    case "t": output.append("\t")
                    case "\\": output.append("\\")
                    case "\"": output.append("\"")
                    default: output.append(next)
                    }
                    index += 2
                } else if ch == "\"" {
                    index += 1
                    return output
                } else {
                    output.append(ch)
                    index += 1
                }
            }
            throw VDFParserError.unterminatedString
        }

        private mutating func readBareString() -> String {
            var output = ""
            while index < characters.count {
                let ch = characters[index]
                if ch.isWhitespace || ch == "{" || ch == "}" || ch == "\"" {
                    break
                }
                output.append(ch)
                index += 1
            }
            return output
        }
    }
}
