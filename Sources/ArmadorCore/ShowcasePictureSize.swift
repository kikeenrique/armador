//
//  ShowcasePictureSize.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The size of a showcase picture in pixels — at 1x, the canvas's size in points.
public struct ShowcasePictureSize: Equatable, Sendable, CustomStringConvertible {
    public let width: Int
    public let height: Int

    /// The orientation the picture's shape says; a square picture reads as portrait.
    public var orientation: ShowcaseOrientation {
        width > height ? .landscape : .portrait
    }

    /// `402×874`.
    public var description: String {
        "\(width)×\(height)"
    }

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }

    /// The same size turned to `orientation`: the long side across for landscape, down for portrait.
    public func turned(to orientation: ShowcaseOrientation) -> ShowcasePictureSize {
        let long = max(width, height)
        let short = min(width, height)
        return orientation == .landscape
            ? ShowcasePictureSize(width: long, height: short)
            : ShowcasePictureSize(width: short, height: long)
    }

    /// The same picture in points: each dimension divided by `scale`, to the nearest whole point.
    ///
    /// Nearest, not truncated: on the iPhone Duo's inner display `XCUIScreen` returns 2006×2852 pixels
    /// for a 2007×2853 framebuffer, one short on each side, and truncating would drop a whole point
    /// from the display's 669×951. A scale of 1 or less leaves the size as it is.
    public func downscaled(by scale: Int) -> ShowcasePictureSize {
        guard scale > 1 else {
            return self
        }
        let divide = { (pixels: Int) in
            max(1, Int((Double(pixels) / Double(scale)).rounded()))
        }
        return ShowcasePictureSize(width: divide(width), height: divide(height))
    }
}
