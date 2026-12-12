/// One validated component of a registration pattern.
enum RoutePathComponent: Sendable {
    case constant(String)
    case parameter(String)
    case partial(Partial)
    case anything
    case catchall

    struct Partial: Sendable {
        let literals: [String]
        let names: [String]
    }

    init(_ value: String, pattern: String) throws {
        switch value {
        case "*": self = .anything
        case "**": self = .catchall
        default:
            guard value.hasPrefix(":") else {
                self = .constant(value)
                return
            }
            var remaining = value.dropFirst()
            guard !remaining.isEmpty else { throw RouteError.invalidPattern(pattern) }
            var names: [String] = []
            var literals: [String] = []
            while let start = remaining.firstIndex(of: "{") {
                let literal = remaining[..<start]
                guard !literal.contains("}"), names.isEmpty || !literal.isEmpty,
                    let end = remaining[start...].firstIndex(of: "}")
                else { throw RouteError.invalidPattern(pattern) }
                let name = remaining[remaining.index(after: start)..<end]
                guard !name.isEmpty, !name.contains("{"), !names.contains(String(name)) else {
                    throw RouteError.invalidPattern(pattern)
                }
                literals.append(String(literal))
                names.append(String(name))
                remaining = remaining[remaining.index(after: end)...]
            }
            guard !remaining.contains("}") else { throw RouteError.invalidPattern(pattern) }
            if names.isEmpty {
                self = .parameter(String(remaining))
            } else {
                literals.append(String(remaining))
                self = .partial(Partial(literals: literals, names: names))
            }
        }
    }
}
