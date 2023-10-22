//
//  FunctionTimer.swift
//  conradkiosk
//
//  Created by Alex da Franca on 02/10/15.
//  Copyright © 2015 Conrad Electronics SE. All rights reserved.
//

import Foundation

/**
A simple timer class to measure elapsed time

Usage:
 ```swift
let timer = FunctionTimer()
// do something time consuming here...
print(timer.elapsedTimeMessage(resetStartTime: true))
 ```
*/

public final class FunctionTimer {

    private var startTime: CFAbsoluteTime
    private let message: String

    public init(withMessage message: String="\n\n-- FunctionTimer: ") {
        startTime = CFAbsoluteTimeGetCurrent()
        self.message = message
    }

    /**
    Get the elapsed time since the last reset (or initialization)
    
    - parameter reset: Boolean, whether to reset start time automatically
    
    - returns: returns seconds as float (CFAbsoluteTime) since the last reset
    */
    public func elapsedTime(resetStartTime reset: Bool = false) -> CFAbsoluteTime {
        let currTime = CFAbsoluteTimeGetCurrent() - startTime
        if reset { resetTimer() }
        return currTime
    }

    /**
    Get a string with the elapsed time
    
    - parameter reset: Boolean, whether to reset start time automatically
    
    - returns: returns a string with a message how many seconds have elapsed since the lats reset
    */
    public func elapsedTimeMessage(resetStartTime reset: Bool = false) -> String {
        return "\(message) \(elapsedTime(resetStartTime: reset)) seconds elapsed since last reset.\n\n"
    }

    /**
    Reset the timer
    */
    public func resetTimer() {
        startTime = CFAbsoluteTimeGetCurrent()
    }

}

/**
Perform a closure after a delay

- parameter delay:   delay in seconds (can be a fraction of a section)
- parameter closure: any closure, which doesn't expect a parameter and dosn't return anything
*/
public func performAfterDelay(_ delay: Double, closure:@escaping () -> Void) {
    DispatchQueue.main.asyncAfter(
        deadline: DispatchTime.now() + Double(Int64(delay * Double(NSEC_PER_SEC))) / Double(NSEC_PER_SEC), execute: closure)
}
