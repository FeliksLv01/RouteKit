import Foundation

/// Delay decoding until a handler needs the parameters. A dry run only checks for a match.
struct RouteMatchParameters {
    let names: [String?]
    let captures: [Substring]

    var values: [String: Any] {
        var result: [String: Any] = [:]
        for (name, capture) in zip(names, captures) {
            guard let name else { continue }
            let value = String(capture)
            result[name] = value.removingPercentEncoding ?? value
        }
        return result
    }
}
