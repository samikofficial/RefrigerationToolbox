import CoreUnits
import Foundation

// MARK: - Errors & Digest Policy

public enum CanonicalEncodingError: Error, Sendable, Equatable, LocalizedError {
    case nonFiniteNumber(Double)
    case missingRootValue
    case invalidUTF8Output
    case invalidJSONInput(String)

    public var errorDescription: String? {
        switch self {
        case .nonFiniteNumber(let value):
            return "Cannot encode non-finite number (\(value)) into Canonical JSON."
        case .missingRootValue:
            return "Encoder did not receive any root value."
        case .invalidUTF8Output:
            return "Canonical JSON writer failed to produce valid UTF-8 data."
        case .invalidJSONInput(let detail):
            return "Invalid JSON input for canonical digest: \(detail)"
        }
    }
}

/// JSON path from document root (e.g., `["trace", "traceId"]`) used for deterministic exclusions.
public struct CanonicalPath: Hashable, Sendable, Codable {
    public let components: [String]

    public init(_ components: [String]) {
        self.components = components
    }
}

/// Standardized exclusion policy when hashing `CalculationResult<Output>`.
public enum ResultDigestPolicy {
    public static let v1Identifier = "v1"
    public static let v1ExcludedPaths: Set<CanonicalPath> = [
        CanonicalPath(["trace", "traceId"]),
        CanonicalPath(["trace", "timestamp"])
    ]
}

// MARK: - Canonical Timestamp

/// Deterministic ISO-8601 UTC millisecond formatter (`en_US_POSIX`).
public enum CanonicalTimestamp {
    public static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.dateFormat = "yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"
        return formatter.string(from: date)
    }
}

// MARK: - Pure Swift RFC 6234 SHA-256

/// Pure-Swift FIPS 180-4 / RFC 6234 SHA-256 implementation guaranteeing identical digests across Linux and Apple platforms.
public enum PureSHA256 {
    private static let k: [UInt32] = [
        0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
        0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
        0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
        0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
        0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
        0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
        0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
        0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2
    ]

    public static func digest(of data: Data) -> [UInt8] {
        var bytes = [UInt8](data)
        let bitLength = UInt64(bytes.count) &* 8

        bytes.append(0x80)
        while (bytes.count % 64) != 56 {
            bytes.append(0x00)
        }
        for shift in stride(from: 56, through: 0, by: -8) {
            bytes.append(UInt8((bitLength >> shift) & 0xff))
        }

        var h: [UInt32] = [
            0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
            0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19
        ]

        var w = [UInt32](repeating: 0, count: 64)
        for chunkStart in stride(from: 0, to: bytes.count, by: 64) {
            for i in 0..<16 {
                let idx = chunkStart + i * 4
                w[i] = (UInt32(bytes[idx]) << 24)
                    | (UInt32(bytes[idx + 1]) << 16)
                    | (UInt32(bytes[idx + 2]) << 8)
                    | UInt32(bytes[idx + 3])
            }
            for i in 16..<64 {
                let s0 = rotateRight(w[i - 15], by: 7) ^ rotateRight(w[i - 15], by: 18) ^ (w[i - 15] >> 3)
                let s1 = rotateRight(w[i - 2], by: 17) ^ rotateRight(w[i - 2], by: 19) ^ (w[i - 2] >> 10)
                w[i] = w[i - 16] &+ s0 &+ w[i - 7] &+ s1
            }

            var a = h[0], b = h[1], c = h[2], d = h[3]
            var e = h[4], f = h[5], g = h[6], hh = h[7]

            for i in 0..<64 {
                let s1 = rotateRight(e, by: 6) ^ rotateRight(e, by: 11) ^ rotateRight(e, by: 25)
                let ch = (e & f) ^ ((~e) & g)
                let temp1 = hh &+ s1 &+ ch &+ k[i] &+ w[i]
                let s0 = rotateRight(a, by: 2) ^ rotateRight(a, by: 13) ^ rotateRight(a, by: 22)
                let maj = (a & b) ^ (a & c) ^ (b & c)
                let temp2 = s0 &+ maj

                hh = g
                g = f
                f = e
                e = d &+ temp1
                d = c
                c = b
                b = a
                a = temp1 &+ temp2
            }

            h[0] = h[0] &+ a
            h[1] = h[1] &+ b
            h[2] = h[2] &+ c
            h[3] = h[3] &+ d
            h[4] = h[4] &+ e
            h[5] = h[5] &+ f
            h[6] = h[6] &+ g
            h[7] = h[7] &+ hh
        }

        var out: [UInt8] = []
        out.reserveCapacity(32)
        for word in h {
            out.append(UInt8((word >> 24) & 0xff))
            out.append(UInt8((word >> 16) & 0xff))
            out.append(UInt8((word >> 8) & 0xff))
            out.append(UInt8(word & 0xff))
        }
        return out
    }

    public static func hex(of data: Data) -> String {
        digest(of: data).map { byte in
            let hexChars = Array("0123456789abcdef")
            return String([hexChars[Int(byte >> 4)], hexChars[Int(byte & 0x0f)]])
        }.joined()
    }

    private static func rotateRight(_ x: UInt32, by n: UInt32) -> UInt32 {
        (x >> n) | (x << (32 - n))
    }
}

// MARK: - Canonical JSON Encoder

public enum CanonicalJSON {
    public static func encode<T: Encodable>(_ value: T, pretty: Bool = false) throws -> Data {
        let node = try toCanonicalValue(value)
        return try serialize(node, pretty: pretty)
    }

    public static func sha256Hex(of data: Data) -> String {
        PureSHA256.hex(of: data)
    }

    public static func digest<T: Encodable>(
        _ value: T,
        excludingPaths: Set<CanonicalPath> = []
    ) throws -> String {
        var node = try toCanonicalValue(value)
        if !excludingPaths.isEmpty {
            node = stripPaths(node, currentPath: [], excluding: excludingPaths)
        }
        let data = try serialize(node, pretty: false)
        return sha256Hex(of: data)
    }

    /// Parses raw UTF-8 JSON data directly into canonical form, strips excluded paths, and computes SHA-256.
    public static func digest(
        jsonData: Data,
        excludingPaths: Set<CanonicalPath> = []
    ) throws -> String {
        var node = try CanonicalJSONParser.parse(jsonData)
        if !excludingPaths.isEmpty {
            node = stripPaths(node, currentPath: [], excluding: excludingPaths)
        }
        let canonical = try serialize(node, pretty: false)
        return sha256Hex(of: canonical)
    }

    private static func toCanonicalValue<T: Encodable>(_ value: T) throws -> CanonicalValue {
        if let special = try interceptSpecialType(value) {
            return special
        }
        let storage = CanonicalBox()
        let encoder = _CanonicalEncoder(storage: storage, codingPath: [])
        try value.encode(to: encoder)
        return storage.value ?? .object(_CanonicalObjectStorage())
    }

    fileprivate static func interceptSpecialType<T>(_ value: T) throws -> CanonicalValue? {
        if let date = value as? Date {
            return .string(CanonicalTimestamp.format(date))
        }
        if let uuid = value as? UUID {
            return .string(uuid.uuidString.lowercased())
        }
        if let url = value as? URL {
            return .string(url.absoluteString)
        }
        if let data = value as? Data {
            return .string(data.base64EncodedString())
        }
        if let decimal = value as? Decimal {
            let dbl = NSDecimalNumber(decimal: decimal).doubleValue
            guard dbl.isFinite else {
                throw CanonicalEncodingError.nonFiniteNumber(dbl)
            }
            return .double(dbl == 0.0 ? 0.0 : dbl)
        }
        return nil
    }

    private static func stripPaths(
        _ node: CanonicalValue,
        currentPath: [String],
        excluding: Set<CanonicalPath>
    ) -> CanonicalValue {
        switch node {
        case .object(let obj):
            let filtered = _CanonicalObjectStorage()
            for (k, childBox) in obj.dict {
                let nextPath = currentPath + [k]
                if excluding.contains(CanonicalPath(nextPath)) {
                    continue
                }
                let childVal = childBox.value ?? .null
                filtered.dict[k] = CanonicalBox(stripPaths(childVal, currentPath: nextPath, excluding: excluding))
            }
            return .object(filtered)
        case .array(let arr):
            let mapped = _CanonicalArrayStorage()
            mapped.items = arr.items.map { box in
                let val = box.value ?? .null
                return CanonicalBox(stripPaths(val, currentPath: currentPath, excluding: excluding))
            }
            return .array(mapped)
        default:
            return node
        }
    }

    private static func serialize(_ node: CanonicalValue, pretty: Bool) throws -> Data {
        var buffer = ""
        try write(node, indent: 0, pretty: pretty, into: &buffer)
        guard let data = buffer.data(using: .utf8) else {
            throw CanonicalEncodingError.invalidUTF8Output
        }
        return data
    }

    private static func write(_ node: CanonicalValue, indent: Int, pretty: Bool, into out: inout String) throws {
        switch node {
        case .null:
            out.append("null")
        case .bool(let b):
            out.append(b ? "true" : "false")
        case .int(let i):
            out.append(String(i))
        case .uint(let u):
            out.append(String(u))
        case .double(let d):
            guard d.isFinite else {
                throw CanonicalEncodingError.nonFiniteNumber(d)
            }
            let normalized = (d == 0.0) ? 0.0 : d
            out.append(normalized.description)
        case .string(let s):
            writeEscapedString(s.precomposedStringWithCanonicalMapping, into: &out)
        case .array(let arr):
            if arr.items.isEmpty {
                out.append("[]")
                return
            }
            out.append("[")
            for (index, box) in arr.items.enumerated() {
                if index > 0 { out.append(",") }
                if pretty {
                    out.append("\n")
                    out.append(String(repeating: "  ", count: indent + 1))
                }
                try write(box.value ?? .null, indent: indent + 1, pretty: pretty, into: &out)
            }
            if pretty {
                out.append("\n")
                out.append(String(repeating: "  ", count: indent))
            }
            out.append("]")
        case .object(let obj):
            if obj.dict.isEmpty {
                out.append("{}")
                return
            }
            let sortedEntries = obj.dict
                .map { ($0.key.precomposedStringWithCanonicalMapping, $0.value) }
                .sorted { $0.0.utf8.lexicographicallyPrecedes($1.0.utf8) }
            out.append("{")
            for (index, entry) in sortedEntries.enumerated() {
                if index > 0 { out.append(",") }
                if pretty {
                    out.append("\n")
                    out.append(String(repeating: "  ", count: indent + 1))
                }
                writeEscapedString(entry.0, into: &out)
                out.append(pretty ? ": " : ":")
                try write(entry.1.value ?? .null, indent: indent + 1, pretty: pretty, into: &out)
            }
            if pretty {
                out.append("\n")
                out.append(String(repeating: "  ", count: indent))
            }
            out.append("}")
        }
    }

    private static func writeEscapedString(_ string: String, into out: inout String) {
        out.append("\"")
        for scalar in string.unicodeScalars {
            switch scalar.value {
            case 0x22: out.append("\\\"")
            case 0x5c: out.append("\\\\")
            case 0x08: out.append("\\b")
            case 0x0c: out.append("\\f")
            case 0x0a: out.append("\\n")
            case 0x0d: out.append("\\r")
            case 0x09: out.append("\\t")
            case 0x00..<0x20:
                let hex = String(scalar.value, radix: 16, uppercase: false)
                out.append("\\u" + String(repeating: "0", count: max(0, 4 - hex.count)) + hex)
            default:
                out.unicodeScalars.append(scalar)
            }
        }
        out.append("\"")
    }
}

// MARK: - Pure Swift JSON Parser (No NSNumber/Bool Ambiguity)

private struct CanonicalJSONParser {
    private let bytes: [UInt8]
    private var idx: Int = 0

    static func parse(_ data: Data) throws -> CanonicalValue {
        var parser = CanonicalJSONParser(bytes: [UInt8](data))
        parser.skipWhitespace()
        let val = try parser.parseValue()
        parser.skipWhitespace()
        guard parser.idx == parser.bytes.count else {
            throw CanonicalEncodingError.invalidJSONInput("Trailing bytes at offset \(parser.idx).")
        }
        return val
    }

    private mutating func skipWhitespace() {
        while idx < bytes.count {
            switch bytes[idx] {
            case 0x20, 0x09, 0x0A, 0x0D:
                idx += 1
            default:
                return
            }
        }
    }

    private mutating func parseValue() throws -> CanonicalValue {
        skipWhitespace()
        guard idx < bytes.count else {
            throw CanonicalEncodingError.invalidJSONInput("Unexpected end of JSON input.")
        }
        switch bytes[idx] {
        case 0x7B: return try parseObject()
        case 0x5B: return try parseArray()
        case 0x22: return .string(try parseString())
        case 0x74:
            try expectLiteral("true")
            return .bool(true)
        case 0x66:
            try expectLiteral("false")
            return .bool(false)
        case 0x6E:
            try expectLiteral("null")
            return .null
        case 0x2D, 0x30...0x39:
            return try parseNumber()
        default:
            throw CanonicalEncodingError.invalidJSONInput("Unexpected byte \(bytes[idx]) at offset \(idx).")
        }
    }

    private mutating func parseObject() throws -> CanonicalValue {
        idx += 1 // '{'
        let storage = _CanonicalObjectStorage()
        skipWhitespace()
        if idx < bytes.count && bytes[idx] == 0x7D {
            idx += 1
            return .object(storage)
        }
        while true {
            skipWhitespace()
            guard idx < bytes.count && bytes[idx] == 0x22 else {
                throw CanonicalEncodingError.invalidJSONInput("Expected string key at offset \(idx).")
            }
            let key = try parseString()
            skipWhitespace()
            guard idx < bytes.count && bytes[idx] == 0x3A else {
                throw CanonicalEncodingError.invalidJSONInput("Expected ':' at offset \(idx).")
            }
            idx += 1
            let val = try parseValue()
            storage.dict[key] = CanonicalBox(val)
            skipWhitespace()
            guard idx < bytes.count else {
                throw CanonicalEncodingError.invalidJSONInput("Unterminated object.")
            }
            if bytes[idx] == 0x7D {
                idx += 1
                return .object(storage)
            }
            guard bytes[idx] == 0x2C else {
                throw CanonicalEncodingError.invalidJSONInput("Expected ',' or '}' at offset \(idx).")
            }
            idx += 1
        }
    }

    private mutating func parseArray() throws -> CanonicalValue {
        idx += 1 // '['
        let storage = _CanonicalArrayStorage()
        skipWhitespace()
        if idx < bytes.count && bytes[idx] == 0x5D {
            idx += 1
            return .array(storage)
        }
        while true {
            let val = try parseValue()
            storage.items.append(CanonicalBox(val))
            skipWhitespace()
            guard idx < bytes.count else {
                throw CanonicalEncodingError.invalidJSONInput("Unterminated array.")
            }
            if bytes[idx] == 0x5D {
                idx += 1
                return .array(storage)
            }
            guard bytes[idx] == 0x2C else {
                throw CanonicalEncodingError.invalidJSONInput("Expected ',' or ']' at offset \(idx).")
            }
            idx += 1
        }
    }

    private mutating func parseString() throws -> String {
        idx += 1 // '"'
        var scalars: [UInt8] = []
        while idx < bytes.count {
            let b = bytes[idx]
            idx += 1
            if b == 0x22 {
                guard let s = String(bytes: scalars, encoding: .utf8) else {
                    throw CanonicalEncodingError.invalidJSONInput("Invalid UTF-8 string.")
                }
                return s
            }
            if b == 0x5C {
                guard idx < bytes.count else {
                    throw CanonicalEncodingError.invalidJSONInput("Incomplete escape sequence.")
                }
                let esc = bytes[idx]
                idx += 1
                switch esc {
                case 0x22: scalars.append(0x22)
                case 0x5C: scalars.append(0x5C)
                case 0x2F: scalars.append(0x2F)
                case 0x62: scalars.append(0x08)
                case 0x66: scalars.append(0x0C)
                case 0x6E: scalars.append(0x0A)
                case 0x72: scalars.append(0x0D)
                case 0x74: scalars.append(0x09)
                case 0x75:
                    let cp1 = try parseHex4()
                    var scalarValue = UInt32(cp1)
                    if (0xD800...0xDBFF).contains(cp1) {
                        guard idx + 1 < bytes.count, bytes[idx] == 0x5C, bytes[idx + 1] == 0x75 else {
                            throw CanonicalEncodingError.invalidJSONInput("Missing low surrogate.")
                        }
                        idx += 2
                        let cp2 = try parseHex4()
                        guard (0xDC00...0xDFFF).contains(cp2) else {
                            throw CanonicalEncodingError.invalidJSONInput("Invalid low surrogate.")
                        }
                        scalarValue = 0x10000 + ((UInt32(cp1 - 0xD800) << 10) | UInt32(cp2 - 0xDC00))
                    }
                    guard let us = UnicodeScalar(scalarValue) else {
                        throw CanonicalEncodingError.invalidJSONInput("Invalid Unicode scalar.")
                    }
                    scalars.append(contentsOf: String(us).utf8)
                default:
                    throw CanonicalEncodingError.invalidJSONInput("Invalid JSON escape byte \(esc).")
                }
            } else {
                scalars.append(b)
            }
        }
        throw CanonicalEncodingError.invalidJSONInput("Unterminated string.")
    }

    private mutating func parseHex4() throws -> UInt16 {
        guard idx + 4 <= bytes.count else {
            throw CanonicalEncodingError.invalidJSONInput("Incomplete \\uXXXX escape.")
        }
        let hexStr = String(decoding: bytes[idx..<(idx + 4)], as: UTF8.self)
        guard let v = UInt16(hexStr, radix: 16) else {
            throw CanonicalEncodingError.invalidJSONInput("Invalid hex escape '\\u\(hexStr)'.")
        }
        idx += 4
        return v
    }

    private mutating func parseNumber() throws -> CanonicalValue {
        let start = idx
        var isFloat = false
        if bytes[idx] == 0x2D { idx += 1 }
        while idx < bytes.count, (0x30...0x39).contains(bytes[idx]) { idx += 1 }
        if idx < bytes.count, bytes[idx] == 0x2E {
            isFloat = true
            idx += 1
            while idx < bytes.count, (0x30...0x39).contains(bytes[idx]) { idx += 1 }
        }
        if idx < bytes.count, bytes[idx] == 0x65 || bytes[idx] == 0x45 {
            isFloat = true
            idx += 1
            if idx < bytes.count, bytes[idx] == 0x2B || bytes[idx] == 0x2D { idx += 1 }
            while idx < bytes.count, (0x30...0x39).contains(bytes[idx]) { idx += 1 }
        }
        let raw = String(decoding: bytes[start..<idx], as: UTF8.self)
        if !isFloat {
            if let i = Int64(raw) { return .int(i) }
            if let u = UInt64(raw) { return .uint(u) }
        }
        guard let d = Double(raw), d.isFinite else {
            throw CanonicalEncodingError.invalidJSONInput("Invalid number '\(raw)'.")
        }
        return .double(d == 0.0 ? 0.0 : d)
    }

    private mutating func expectLiteral(_ literal: String) throws {
        let expected = Array(literal.utf8)
        guard idx + expected.count <= bytes.count, Array(bytes[idx..<(idx + expected.count)]) == expected else {
            throw CanonicalEncodingError.invalidJSONInput("Expected '\(literal)' at offset \(idx).")
        }
        idx += expected.count
    }
}

// MARK: - Internal Encoder Machinery (Reference-Backed Tree)

private enum CanonicalValue {
    case null
    case bool(Bool)
    case int(Int64)
    case uint(UInt64)
    case double(Double)
    case string(String)
    case array(_CanonicalArrayStorage)
    case object(_CanonicalObjectStorage)
}

private final class CanonicalBox {
    var value: CanonicalValue?
    init(_ value: CanonicalValue? = nil) {
        self.value = value
    }
}

private final class _CanonicalObjectStorage {
    var dict: [String: CanonicalBox] = [:]
}

private final class _CanonicalArrayStorage {
    var items: [CanonicalBox] = []
}

private struct _CanonicalEncoder: Encoder {
    let storage: CanonicalBox
    let codingPath: [CodingKey]
    var userInfo: [CodingUserInfoKey: Any] { [:] }

    func container<Key: CodingKey>(keyedBy type: Key.Type) -> KeyedEncodingContainer<Key> {
        KeyedEncodingContainer(_CanonicalKeyedContainer<Key>(storage: storage, codingPath: codingPath))
    }

    func unkeyedContainer() -> UnkeyedEncodingContainer {
        _CanonicalUnkeyedContainer(storage: storage, codingPath: codingPath)
    }

    func singleValueContainer() -> SingleValueEncodingContainer {
        _CanonicalSingleValueContainer(storage: storage, codingPath: codingPath)
    }
}

private struct _CanonicalKeyedContainer<Key: CodingKey>: KeyedEncodingContainerProtocol {
    let storage: CanonicalBox
    let codingPath: [CodingKey]
    private let obj: _CanonicalObjectStorage

    init(storage: CanonicalBox, codingPath: [CodingKey]) {
        self.storage = storage
        self.codingPath = codingPath
        if case .object(let existing) = storage.value {
            self.obj = existing
        } else {
            let created = _CanonicalObjectStorage()
            storage.value = .object(created)
            self.obj = created
        }
    }

    private func set(_ val: CanonicalValue, forKey key: Key) {
        obj.dict[key.stringValue] = CanonicalBox(val)
    }

    private func childBox(forKey key: Key) -> CanonicalBox {
        if let existing = obj.dict[key.stringValue] {
            return existing
        }
        let child = CanonicalBox()
        obj.dict[key.stringValue] = child
        return child
    }

    mutating func encodeNil(forKey key: Key) throws { set(.null, forKey: key) }
    mutating func encode(_ value: Bool, forKey key: Key) throws { set(.bool(value), forKey: key) }
    mutating func encode(_ value: String, forKey key: Key) throws { set(.string(value), forKey: key) }
    mutating func encode(_ value: Double, forKey key: Key) throws {
        guard value.isFinite else { throw CanonicalEncodingError.nonFiniteNumber(value) }
        set(.double(value == 0.0 ? 0.0 : value), forKey: key)
    }
    mutating func encode(_ value: Float, forKey key: Key) throws { try encode(Double(value), forKey: key) }
    mutating func encode(_ value: Int, forKey key: Key) throws { set(.int(Int64(value)), forKey: key) }
    mutating func encode(_ value: Int8, forKey key: Key) throws { set(.int(Int64(value)), forKey: key) }
    mutating func encode(_ value: Int16, forKey key: Key) throws { set(.int(Int64(value)), forKey: key) }
    mutating func encode(_ value: Int32, forKey key: Key) throws { set(.int(Int64(value)), forKey: key) }
    mutating func encode(_ value: Int64, forKey key: Key) throws { set(.int(value), forKey: key) }
    mutating func encode(_ value: UInt, forKey key: Key) throws { set(.uint(UInt64(value)), forKey: key) }
    mutating func encode(_ value: UInt8, forKey key: Key) throws { set(.uint(UInt64(value)), forKey: key) }
    mutating func encode(_ value: UInt16, forKey key: Key) throws { set(.uint(UInt64(value)), forKey: key) }
    mutating func encode(_ value: UInt32, forKey key: Key) throws { set(.uint(UInt64(value)), forKey: key) }
    mutating func encode(_ value: UInt64, forKey key: Key) throws { set(.uint(value), forKey: key) }

    mutating func encode<T: Encodable>(_ value: T, forKey key: Key) throws {
        if let special = try CanonicalJSON.interceptSpecialType(value) {
            set(special, forKey: key)
            return
        }
        let child = CanonicalBox()
        let childEncoder = _CanonicalEncoder(storage: child, codingPath: codingPath + [key])
        try value.encode(to: childEncoder)
        set(child.value ?? .object(_CanonicalObjectStorage()), forKey: key)
    }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy keyType: NestedKey.Type, forKey key: Key) -> KeyedEncodingContainer<NestedKey> {
        KeyedEncodingContainer(_CanonicalKeyedContainer<NestedKey>(storage: childBox(forKey: key), codingPath: codingPath + [key]))
    }

    mutating func nestedUnkeyedContainer(forKey key: Key) -> UnkeyedEncodingContainer {
        _CanonicalUnkeyedContainer(storage: childBox(forKey: key), codingPath: codingPath + [key])
    }

    mutating func superEncoder() -> Encoder {
        _CanonicalEncoder(storage: storage, codingPath: codingPath)
    }

    mutating func superEncoder(forKey key: Key) -> Encoder {
        _CanonicalEncoder(storage: childBox(forKey: key), codingPath: codingPath + [key])
    }
}

private struct _CanonicalUnkeyedContainer: UnkeyedEncodingContainer {
    let storage: CanonicalBox
    let codingPath: [CodingKey]
    private let arr: _CanonicalArrayStorage
    var count: Int { arr.items.count }

    init(storage: CanonicalBox, codingPath: [CodingKey]) {
        self.storage = storage
        self.codingPath = codingPath
        if case .array(let existing) = storage.value {
            self.arr = existing
        } else {
            let created = _CanonicalArrayStorage()
            storage.value = .array(created)
            self.arr = created
        }
    }

    private func append(_ val: CanonicalValue) {
        arr.items.append(CanonicalBox(val))
    }

    mutating func encodeNil() throws { append(.null) }
    mutating func encode(_ value: Bool) throws { append(.bool(value)) }
    mutating func encode(_ value: String) throws { append(.string(value)) }
    mutating func encode(_ value: Double) throws {
        guard value.isFinite else { throw CanonicalEncodingError.nonFiniteNumber(value) }
        append(.double(value == 0.0 ? 0.0 : value))
    }
    mutating func encode(_ value: Float) throws { try encode(Double(value)) }
    mutating func encode(_ value: Int) throws { append(.int(Int64(value))) }
    mutating func encode(_ value: Int8) throws { append(.int(Int64(value))) }
    mutating func encode(_ value: Int16) throws { append(.int(Int64(value))) }
    mutating func encode(_ value: Int32) throws { append(.int(Int64(value))) }
    mutating func encode(_ value: Int64) throws { append(.int(value)) }
    mutating func encode(_ value: UInt) throws { append(.uint(UInt64(value))) }
    mutating func encode(_ value: UInt8) throws { append(.uint(UInt64(value))) }
    mutating func encode(_ value: UInt16) throws { append(.uint(UInt64(value))) }
    mutating func encode(_ value: UInt32) throws { append(.uint(UInt64(value))) }
    mutating func encode(_ value: UInt64) throws { append(.uint(value)) }

    mutating func encode<T: Encodable>(_ value: T) throws {
        if let special = try CanonicalJSON.interceptSpecialType(value) {
            append(special)
            return
        }
        let child = CanonicalBox()
        let childEncoder = _CanonicalEncoder(storage: child, codingPath: codingPath)
        try value.encode(to: childEncoder)
        append(child.value ?? .object(_CanonicalObjectStorage()))
    }

    mutating func nestedContainer<NestedKey: CodingKey>(keyedBy keyType: NestedKey.Type) -> KeyedEncodingContainer<NestedKey> {
        let child = CanonicalBox()
        arr.items.append(child)
        return KeyedEncodingContainer(_CanonicalKeyedContainer<NestedKey>(storage: child, codingPath: codingPath))
    }

    mutating func nestedUnkeyedContainer() -> UnkeyedEncodingContainer {
        let child = CanonicalBox()
        arr.items.append(child)
        return _CanonicalUnkeyedContainer(storage: child, codingPath: codingPath)
    }

    mutating func superEncoder() -> Encoder {
        let child = CanonicalBox()
        arr.items.append(child)
        return _CanonicalEncoder(storage: child, codingPath: codingPath)
    }
}

private struct _CanonicalSingleValueContainer: SingleValueEncodingContainer {
    let storage: CanonicalBox
    let codingPath: [CodingKey]

    mutating func encodeNil() throws { storage.value = .null }
    mutating func encode(_ value: Bool) throws { storage.value = .bool(value) }
    mutating func encode(_ value: String) throws { storage.value = .string(value) }
    mutating func encode(_ value: Double) throws {
        guard value.isFinite else { throw CanonicalEncodingError.nonFiniteNumber(value) }
        storage.value = .double(value == 0.0 ? 0.0 : value)
    }
    mutating func encode(_ value: Float) throws { try encode(Double(value)) }
    mutating func encode(_ value: Int) throws { storage.value = .int(Int64(value)) }
    mutating func encode(_ value: Int8) throws { storage.value = .int(Int64(value)) }
    mutating func encode(_ value: Int16) throws { storage.value = .int(Int64(value)) }
    mutating func encode(_ value: Int32) throws { storage.value = .int(Int64(value)) }
    mutating func encode(_ value: Int64) throws { storage.value = .int(value) }
    mutating func encode(_ value: UInt) throws { storage.value = .uint(UInt64(value)) }
    mutating func encode(_ value: UInt8) throws { storage.value = .uint(UInt64(value)) }
    mutating func encode(_ value: UInt16) throws { storage.value = .uint(UInt64(value)) }
    mutating func encode(_ value: UInt32) throws { storage.value = .uint(UInt64(value)) }
    mutating func encode(_ value: UInt64) throws { storage.value = .uint(value) }

    mutating func encode<T: Encodable>(_ value: T) throws {
        if let special = try CanonicalJSON.interceptSpecialType(value) {
            storage.value = special
            return
        }
        let child = CanonicalBox()
        let childEncoder = _CanonicalEncoder(storage: child, codingPath: codingPath)
        try value.encode(to: childEncoder)
        storage.value = child.value ?? .object(_CanonicalObjectStorage())
    }
}
