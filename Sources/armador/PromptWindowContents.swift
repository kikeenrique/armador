//
//  PromptWindowContents.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  What `armador sim-answer-microphone-prompt` read from one window through the Accessibility API: its
//  title, its texts, and its buttons with their titles. Built by walking the window's element tree —
//  `AXUIElementCopyAttributeValue` for `kAXRoleAttribute`, `kAXTitleAttribute`, `kAXValueAttribute`,
//  `kAXDescriptionAttribute` and `kAXChildrenAttribute` (ApplicationServices, "Accessibility" reference) —
//  bounded in depth and size so a large window cannot stall the poll. macOS only.
//

#if os(macOS)
    import ApplicationServices
    import Foundation

    struct PromptWindowContents {
        /// The deepest level read below the window.
        static let maximumDepth = 10
        /// The most elements read in one window.
        static let maximumElements = 400

        /// The window's title, or an empty string.
        let title: String
        /// The window's title and every static text or text area value inside it, in tree order.
        let texts: [String]
        /// The window's buttons, in tree order.
        let buttons: [AXUIElement]
        /// Each button's title (its description when it has no title), parallel to ``buttons``.
        let buttonTitles: [String]

        /// A key that changes when what the window shows changes — used to log a window once, not every poll.
        var signature: String {
            ([title] + texts + ["|"] + buttonTitles).joined(separator: "\u{1F}")
        }

        /// Read `window`'s title, texts and buttons.
        init(window: AXUIElement) {
            let windowTitle = Self.string(window, kAXTitleAttribute) ?? ""
            var texts = windowTitle.isEmpty ? [] : [windowTitle]
            var buttons: [AXUIElement] = []
            var buttonTitles: [String] = []
            var queue: [(element: AXUIElement, depth: Int)] = [(window, 0)]
            var visited = 0
            while !queue.isEmpty, visited < Self.maximumElements {
                let (element, depth) = queue.removeFirst()
                visited += 1
                let role = Self.string(element, kAXRoleAttribute) ?? ""
                switch role {
                case kAXStaticTextRole,
                     kAXTextAreaRole:
                    if let value = Self.string(element, kAXValueAttribute), !value.isEmpty {
                        texts.append(value)
                    }
                case kAXButtonRole:
                    let title = Self.string(element, kAXTitleAttribute) ?? ""
                    buttons.append(element)
                    buttonTitles.append(title.isEmpty ? Self.string(element, kAXDescriptionAttribute) ?? "" : title)
                default:
                    break
                }
                if depth < Self.maximumDepth {
                    queue += Self.children(of: element).map { ($0, depth + 1) }
                }
            }
            title = windowTitle
            self.texts = texts
            self.buttons = buttons
            self.buttonTitles = buttonTitles
        }

        /// The string value of `attribute`, or nil when the element has none (or the read failed).
        static func string(_ element: AXUIElement, _ attribute: String) -> String? {
            var value: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else {
                return nil
            }
            return value as? String
        }

        /// The element's children, or none.
        static func children(of element: AXUIElement) -> [AXUIElement] {
            elements(element, kAXChildrenAttribute).elements
        }

        /// The elements in an array-valued attribute (`kAXWindowsAttribute`, `kAXChildrenAttribute`), with
        /// the read's AX error so a caller can log why a read came back empty.
        static func elements(_ element: AXUIElement, _ attribute: String) -> (elements: [AXUIElement], error: AXError) {
            var value: CFTypeRef?
            let error = AXUIElementCopyAttributeValue(element, attribute as CFString, &value)
            guard error == .success else {
                return ([], error)
            }
            return ((value as? [AXUIElement]) ?? [], error)
        }
    }
#endif
