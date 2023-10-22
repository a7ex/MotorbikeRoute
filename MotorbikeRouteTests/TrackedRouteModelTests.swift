//
//  TrackedRouteModelTests.swift
//  MotorbikeRouteTests
//
//  Created by Alex da Franca on 07.10.23.
//

import XCTest
import SwiftData
@testable import MotorbikeRoute

final class TrackedRouteModelTests: XCTestCase {
    
    private var testData = [TrackPoint]()

    override func setUpWithError() throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: TrackPoint.self, configurations: config)
        testData = try loadTestDataFromFile()
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testInitialization() throws {
        let sut = TrackedRouteModel()
        sut.trackpoints = testData
        XCTAssertEqual(37169, sut.coords.count)
    }

    func testPerformanceExample() throws {
        let sut = TrackedRouteModel()
        self.measure {
            sut.trackpoints = testData
        }
    }
    
    private func loadTestDataFromFile() throws -> [TrackPoint] {
        guard let url = Bundle(for: Self.self).url(forResource: "Route", withExtension: "csv") else {
            throw NSError(domain: "MotorbikeRouteTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to find resource 'Route.csv'"])
        }
        let data = try String(contentsOf: url)
        return [TrackPoint](csvString: data)
    }

}
