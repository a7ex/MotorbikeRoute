//
//  TrackedRouteModelTests.swift
//  MotorbikeRouteTests
//
//  Created by Alex da Franca on 07.10.23.
//

import XCTest
import SwiftData
@testable import MotorbikeRoute

@MainActor
final class TrackedRouteModelTests: XCTestCase {
    private var testData = [[ProcessedTrackPoint]]()

    override func setUp() async throws {
        try await super.setUp()
        testData = try await loadTestDataFromFile()
    }

    func testInitialization() throws {
        let sut = TrackedRouteModel()
        sut.loadRoute(with: testData)
        XCTAssertEqual(36285, sut.coords.count)
    }

    func testPerformanceExample() throws {
        let sut = TrackedRouteModel()
        self.measure {
            sut.loadRoute(with: testData)
        }
    }
    
    private func loadTestDataFromFile() async throws -> [[ProcessedTrackPoint]] {
        guard let url = Bundle(for: Self.self).url(forResource: "Route", withExtension: "csv") else {
            throw NSError(domain: "MotorbikeRouteTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to find resource 'Route.csv'"])
        }
        let data = try String(contentsOf: url)
        return await [[ProcessedTrackPoint]](csvString: data)
    }

}
