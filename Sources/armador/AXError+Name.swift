//
//  AXError+Name.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A readable name for an Accessibility API error code, for `sim-answer-microphone-prompt`'s log lines —
//  the raw number alone (`-25211`) says nothing to a reader of a CI log. macOS only.
//

#if os(macOS)
    import ApplicationServices

    extension AXError {
        /// The case name and raw code, e.g. `apiDisabled (-25211)`.
        var name: String {
            "\(caseName) (\(rawValue))"
        }

        /// The case name alone.
        var caseName: String {
            switch self {
            case .success:
                "success"
            case .failure:
                "failure"
            case .illegalArgument:
                "illegalArgument"
            case .invalidUIElement:
                "invalidUIElement"
            case .invalidUIElementObserver:
                "invalidUIElementObserver"
            case .cannotComplete:
                "cannotComplete"
            case .attributeUnsupported:
                "attributeUnsupported"
            case .actionUnsupported:
                "actionUnsupported"
            case .notificationUnsupported:
                "notificationUnsupported"
            case .notImplemented:
                "notImplemented"
            case .notificationAlreadyRegistered:
                "notificationAlreadyRegistered"
            case .notificationNotRegistered:
                "notificationNotRegistered"
            case .apiDisabled:
                "apiDisabled"
            case .noValue:
                "noValue"
            case .parameterizedAttributeUnsupported:
                "parameterizedAttributeUnsupported"
            case .notEnoughPrecision:
                "notEnoughPrecision"
            @unknown default:
                "unknown"
            }
        }
    }
#endif
