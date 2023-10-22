//
//  TrackedRouteModelTests.swift
//  MotorbikeRouteTests
//
//  Created by Alex da Franca on 07.10.23.
//

import XCTest
@testable import MotorbikeRoute

final class TrackedRouteModelTests: XCTestCase {
    
    private var testData = [TrackPoint]()

    override func setUpWithError() throws {
        testData = try loadTestDataFromFile()
    }

    override func tearDownWithError() throws {
        // Put teardown code here. This method is called after the invocation of each test method in the class.
    }

    func testInitialization() throws {
        let sut = TrackedRouteModel()
        sut.trackpoints = testData
        XCTAssertEqual(10, sut.coords.count)
    }

    func testPerformanceExample() throws {
        // This is an example of a performance test case.
        self.measure {
            // Put the code you want to measure the time of here.
        }
    }
    
    private func loadTestDataFromFile() throws -> [TrackPoint] {
        guard let url = Bundle(for: Self.self).url(forResource: "Route", withExtension: "csv") else {
            throw NSError(domain: "MotorbikeRouteTests", code: 1, userInfo: [NSLocalizedDescriptionKey: "Unable to find resource 'Route.csv'"])
        }
        return try [TrackPoint](csvFilePath: url)
    }

}
