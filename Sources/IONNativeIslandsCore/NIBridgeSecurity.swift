import CoreFoundation
import Foundation

struct NIBridgeError: Error, Equatable {
    let code: String
    let message: String

    init(_ code: String, _ message: String) {
        self.code = code
        self.message = message
    }
}

/// A component command the page may send, read from its wire `method`.
enum NIIslandCommand: Equatable {
    case create(instance: Int)
    case update
}

/// Shape checks on what the page sends before native acts on it.
enum NIBridgeSecurity {
    /// Checks a command's envelope. Its params are checked with the operation payload that carries them.
    static func command(
        island: String,
        type: String,
        method: String,
        instance: Int?
    )
        -> Result<NIIslandCommand, NIBridgeError> {
        if let error = tokenError(island, kind: "native component id") ??
            tokenError(method, kind: "command") ??
            tokenError(type, kind: "native component type") {
            return .failure(error)
        }
        let command: NIIslandCommand
        switch method {
        case "create":
            guard let instance, instance >= 1 else {
                return .failure(NIBridgeError("invalid_request", "command create must carry a positive integer instance"))
            }
            command = .create(instance: instance)
        case "update":
            command = .update
        default:
            return .failure(NIBridgeError("unknown_command", "'\(method)' is not a supported native component command"))
        }
        return .success(command)
    }

    static func operationError(
        _ operation: String,
        payload: [String: Any]
    )
        -> NIBridgeError? {
        if let error = tokenError(operation, kind: "operation") { return error }
        guard isJSONValue(payload) else {
            return NIBridgeError("invalid_request", "operation payload must be JSON-compatible")
        }
        return nil
    }

    static func commandInstance(_ value: Any?) -> Int? {
        guard let instance = NISafeGeometry.strictInteger(value), instance >= 1, instance <= Int(Int32.max) else { return nil }
        return instance
    }

    private static func tokenError(_ value: String, kind: String) -> NIBridgeError? {
        NILayoutValidation.validIdentifier(value) ? nil : NIBridgeError("invalid_request", "malformed \(kind)")
    }

    /// How deeply params may nest: far more than any component needs, few enough to walk safely.
    static let maxDepth = 64

    private static let stringType = CFStringGetTypeID()
    private static let numberType = CFNumberGetTypeID()
    private static let booleanType = CFBooleanGetTypeID()
    private static let nullType = CFNullGetTypeID()
    private static let arrayType = CFArrayGetTypeID()
    private static let dictionaryType = CFDictionaryGetTypeID()

    /// Reads each value by its Core Foundation type: a Swift `as?` per value, or a cast of each level
    /// to `[Any]` or `[String: Any]`, costs milliseconds on a payload of a thousand values. A Swift
    /// value is bridged once here, so one with no JSON type (a `Date`) is still refused.
    private static func isJSONValue(_ value: Any) -> Bool {
        isJSONObject(value as AnyObject, depth: 0)
    }

    private static func isJSONObject(_ object: AnyObject, depth: Int) -> Bool {
        guard depth <= maxDepth else { return false }
        let type = CFGetTypeID(object)
        if type == stringType || type == booleanType || type == nullType {
            return true
        }
        if type == numberType {
            return unsafeBitCast(object, to: NSNumber.self).doubleValue.isFinite
        }
        if type == arrayType {
            let array = unsafeBitCast(object, to: CFArray.self)
            for index in 0..<CFArrayGetCount(array) {
                guard let element = CFArrayGetValueAtIndex(array, index),
                      isJSONObject(Unmanaged<AnyObject>.fromOpaque(element).takeUnretainedValue(), depth: depth + 1)
                else { return false }
            }
            return true
        }
        if type == dictionaryType {
            let dictionary = unsafeBitCast(object, to: CFDictionary.self)
            let count = CFDictionaryGetCount(dictionary)
            let keys = UnsafeMutablePointer<UnsafeRawPointer?>.allocate(capacity: count)
            let values = UnsafeMutablePointer<UnsafeRawPointer?>.allocate(capacity: count)
            defer {
                keys.deallocate()
                values.deallocate()
            }
            CFDictionaryGetKeysAndValues(dictionary, keys, values)
            for index in 0..<count {
                guard let key = keys[index], let value = values[index],
                      CFGetTypeID(Unmanaged<AnyObject>.fromOpaque(key).takeUnretainedValue()) == stringType,
                      isJSONObject(Unmanaged<AnyObject>.fromOpaque(value).takeUnretainedValue(), depth: depth + 1)
                else { return false }
            }
            return true
        }
        return false
    }
}
