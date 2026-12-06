import Foundation

/// ISO 817 / GOST EN 378 refrigerant safety classification.
public enum ASHRAESafetyClass: String, Sendable, Hashable, Codable, CaseIterable {
    case a1 = "A1"
    case a2l = "A2L"
    case a3 = "A3"
    case b2l = "B2L"
}

/// Glide behavior classification along an isobaric phase change.
public enum GlideClassification: String, Sendable, Hashable, Codable {
    case pure
    case azeotropic
    case quasiAzeotropic
    case zeotropic
}

/// Closed set of the 9 supported refrigerants defined in `AGENTS.md` §2.4.
/// Hidden substitution between refrigerants (e.g. R404A <-> R507 or R448A <-> R449A) is strictly prohibited.
public enum Refrigerant: String, CaseIterable, Sendable, Hashable, Codable {
    case R404A
    case R134a
    case R507
    case R448A
    case R449A
    case R32
    case R410A
    case R290
    case R717

    /// Canonical fluid identifier passed to CoolProp (explicit alias mapping for R507 -> R507A).
    public var coolPropName: String {
        switch self {
        case .R507:
            return "R507A"
        case .R404A, .R134a, .R448A, .R449A, .R32, .R410A, .R290, .R717:
            return rawValue
        }
    }

    public var ashraeSafetyClass: ASHRAESafetyClass {
        switch self {
        case .R404A, .R134a, .R507, .R448A, .R449A, .R410A:
            return .a1
        case .R32:
            return .a2l
        case .R290:
            return .a3
        case .R717:
            return .b2l
        }
    }

    public var glideClassification: GlideClassification {
        switch self {
        case .R134a, .R32, .R290, .R717:
            return .pure
        case .R507:
            return .azeotropic
        case .R410A:
            return .quasiAzeotropic
        case .R404A, .R448A, .R449A:
            return .zeotropic
        }
    }

    /// True for zeotropic blends where `bubblePoint` (`Q=0`) and `dewPoint` (`Q=1`) diverge meaningfully.
    public var isZeotropic: Bool {
        glideClassification == .zeotropic
    }

    /// Ammonia (`R717`) is chemically incompatible with copper/brass piping and valves.
    public var isCopperCompatible: Bool {
        self != .R717
    }
}
