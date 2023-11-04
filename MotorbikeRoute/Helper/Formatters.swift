import SwiftUI

struct Formatters {
    static let date: DateFormatter = {
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSSS ZZZZ"
        return dateFormatter
    }()
}
