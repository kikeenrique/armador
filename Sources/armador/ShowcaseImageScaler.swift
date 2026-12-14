//
//  ShowcaseImageScaler.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
#if canImport(ImageIO)
    import CoreGraphics
    import ImageIO
#endif
#if canImport(AppKit)
    import AppKit
#endif

/// Writes a showcase PNG at @1x: the native capture with its width and height divided by the device's
/// screen scale, to the nearest whole point (`ShowcasePictureSize.downscaled(by:)`), through
/// CoreGraphics and ImageIO.
///
/// Darwin-only, like the run itself; on Linux, where armador still has to compile, it refuses.
enum ShowcaseImageScaler {
    /// The host display's backing scale — the Mac canvas's window pictures are captured at it. 1 where
    /// AppKit is absent or no screen answers.
    @MainActor static var hostBackingScale: Int {
        #if canImport(AppKit)
            Int((NSScreen.main?.backingScaleFactor ?? 1).rounded())
        #else
            1
        #endif
    }

    /// The pixel size of the image at `url`; nil when it cannot be read, or where ImageIO is absent.
    static func pixelSize(of url: URL) -> ShowcasePictureSize? {
        #if canImport(ImageIO)
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
                return nil
            }
            return ShowcasePictureSize(width: image.width, height: image.height)
        #else
            return nil
        #endif
    }

    /// Writes `source` to `destination` with each dimension divided by `scale`, to the nearest whole
    /// point. A scale of 1 or less copies the file as it is.
    static func writeDownscaled(from source: URL, to destination: URL, scale: Int) throws {
        guard scale > 1 else {
            try FileManager.default.copyItem(at: source, to: destination)
            return
        }
        #if canImport(ImageIO)
            guard let imageSource = CGImageSourceCreateWithURL(source as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(imageSource, 0, nil) else {
                throw ValidationError("cannot read the PNG at \(source.path)")
            }
            let points = ShowcasePictureSize(width: image.width, height: image.height).downscaled(by: scale)
            let width = points.width
            let height = points.height
            guard let context = CGContext(data: nil,
                                          width: width,
                                          height: height,
                                          bitsPerComponent: 8,
                                          bytesPerRow: 0,
                                          space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
                throw ValidationError("cannot make a \(width)×\(height) bitmap for \(source.lastPathComponent)")
            }
            context.interpolationQuality = .high
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            guard let scaled = context.makeImage(),
                  let output = CGImageDestinationCreateWithURL(destination as CFURL, "public.png" as CFString, 1, nil) else {
                throw ValidationError("cannot write the PNG at \(destination.path)")
            }
            CGImageDestinationAddImage(output, scaled, nil)
            guard CGImageDestinationFinalize(output) else {
                throw ValidationError("cannot finish the PNG at \(destination.path)")
            }
        #else
            throw ValidationError("downscaling a showcase PNG needs ImageIO, which this platform does not have")
        #endif
    }
}
