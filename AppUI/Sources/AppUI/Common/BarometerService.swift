import CoreUnits
import Foundation
import ReportEngine
#if canImport(CoreMotion)
import CoreMotion
#endif

/// Errors emitted while reading the device barometric pressure sensor.
public enum BarometerError: Error, Sendable, Equatable {
    case unavailable
    case permissionDenied
    case timeout
    case outOfPhysicalRange(Double)

    public func localizedDescription(isRU: Bool) -> String {
        switch self {
        case .unavailable:
            return isRU
                ? "Барометр недоступен на этом устройстве (например, в симуляторе). Выберите P_атм вручную."
                : "Barometer is unavailable on this device (e.g., simulator). Select P_atm manually."
        case .permissionDenied:
            return isRU
                ? "Нет разрешения на доступ к датчику движения и барометру. Разрешите доступ в Настройках iOS."
                : "Motion & barometer permission denied. Enable access in iOS Settings."
        case .timeout:
            return isRU
                ? "Не удалось получить показания барометра за отведённое время. Повторите попытку."
                : "Timed out waiting for a barometer reading. Please try again."
        case .outOfPhysicalRange(let barAbs):
            let pStr = EngineeringFormatting.formatNumber(barAbs, decimals: 4, language: isRU ? .ru : .en)
            return isRU
                ? "Показание барометра (\(pStr) бар (абс.)) вне допустимого физического диапазона 0,50–1,15 бар (абс.)."
                : "Barometer reading (\(pStr) bar(a)) is outside physical range 0.50–1.15 bar(a)."
        }
    }
}

/// Pure, testable validator converting `CMAltitudeData.pressure` (kPa) into `AtmosphericReference`.
public enum BarometerPressureValidator {
    public static let minBarAbs: Double = 0.50
    public static let maxBarAbs: Double = 1.15

    public static func atmosphericReference(fromKilopascals kPa: Double) throws -> AtmosphericReference {
        guard kPa.isFinite else {
            throw BarometerError.outOfPhysicalRange(kPa)
        }
        let barAbs = kPa / 100.0
        guard barAbs >= minBarAbs && barAbs <= maxBarAbs else {
            throw BarometerError.outOfPhysicalRange(barAbs)
        }
        return try AtmosphericReference.barAbs(barAbs)
    }
}

/// Single-shot iPhone barometer reader using `CoreMotion.CMAltimeter`.
/// Never fabricates fallback pressure values when unavailable or denied.
@MainActor
public final class BarometerService {
    public init() {}

    public func measureCurrentAtmosphericPressure(timeoutSeconds: Double = 4.0) async throws -> AtmosphericReference {
        #if canImport(CoreMotion)
        guard CMAltimeter.isRelativeAltitudeAvailable() else {
            throw BarometerError.unavailable
        }
        let authStatus = CMAltimeter.authorizationStatus()
        if authStatus == .denied || authStatus == .restricted {
            throw BarometerError.permissionDenied
        }

        let altimeter = CMAltimeter()
        return try await withCheckedThrowingContinuation { continuation in
            var hasResumed = false
            var timeoutTask: Task<Void, Never>?

            func finish(_ result: Result<AtmosphericReference, Error>) {
                guard !hasResumed else { return }
                hasResumed = true
                timeoutTask?.cancel()
                altimeter.stopRelativeAltitudeUpdates()
                continuation.resume(with: result)
            }

            timeoutTask = Task { @MainActor in
                let clampedSeconds = timeoutSeconds.isFinite ? min(max(0.5, timeoutSeconds), 30.0) : 4.0
                let nanos = UInt64(clampedSeconds * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanos)
                finish(.failure(BarometerError.timeout))
            }

            altimeter.startRelativeAltitudeUpdates(to: .main) { data, error in
                // Extract Sendable primitives before crossing into @MainActor Task (Swift 6 strict concurrency).
                let pressureKPa = data?.pressure.doubleValue
                let nsErr = error as NSError?
                let errDomain = nsErr?.domain
                let errCode = nsErr?.code
                let errMessage = error?.localizedDescription
                let hasError = (error != nil)
                let authDeniedCode = Int(CMErrorMotionActivityNotAuthorized.rawValue)

                Task { @MainActor in
                    if hasError {
                        if errDomain == CMErrorDomain && errCode == authDeniedCode {
                            finish(.failure(BarometerError.permissionDenied))
                        } else {
                            finish(
                                .failure(
                                    NSError(
                                        domain: errDomain ?? CMErrorDomain,
                                        code: errCode ?? -1,
                                        userInfo: [NSLocalizedDescriptionKey: errMessage ?? "Barometer error"]
                                    )
                                )
                            )
                        }
                        return
                    }
                    guard let pressureKPa else { return }
                    do {
                        let ref = try BarometerPressureValidator.atmosphericReference(
                            fromKilopascals: pressureKPa
                        )
                        finish(.success(ref))
                    } catch {
                        finish(.failure(error))
                    }
                }
            }
        }
        #else
        throw BarometerError.unavailable
        #endif
    }
}
