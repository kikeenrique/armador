//
//  SimulatorHostAppError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Why ``SimulatorHostApp/resolve(developerDirectory:fileExists:)`` could not name a GUI to open.
public enum SimulatorHostAppError: Error, CustomStringConvertible, Equatable {
    /// Neither generation's app is inside the commanded Xcode. Names BOTH paths and the developer
    /// directory, because the answer is nearly always "the wrong Xcode is in charge of this run".
    case noHostApp(developerDirectory: String, simulatorPath: String, deviceHubPath: String)

    public var description: String {
        switch self {
        case let .noHostApp(developerDirectory, simulatorPath, deviceHubPath):
            """
            no simulator host GUI in the Xcode this run is pinned to (\(developerDirectory)) — \
            looked for \(simulatorPath) (Xcode ≤ 26) and \(deviceHubPath) (Xcode 27+). \
            \(DeveloperDirectoryError.thePinIsTheContract)
            """
        }
    }
}
