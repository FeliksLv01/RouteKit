import Foundation

struct RouteTrie<Output> {
    typealias Node = RouteTrieNode<Output>
    let root: Node

    func route(path: [String]) -> (output: Output, parameters: RouteMatchParameters)? {
        var captures: [Substring] = []
        guard let endpoint = match(root, path: path[...], captures: &captures) else { return nil }
        return (endpoint.output, RouteMatchParameters(names: endpoint.names, captures: captures))
    }

    /// Failed branches restore the capture stack before trying a sibling or catchall.
    private func match(_ node: Node, path: ArraySlice<String>, captures: inout [Substring]) -> Node.Endpoint? {
        guard let segment = path.first else { return node.endpoint }
        let rest = path.dropFirst()
        if let child = node.constants[segment], let result = match(child, path: rest, captures: &captures) {
            return result
        }
        let count = captures.count
        if let child = node.wildcard {
            captures.append(segment[...])
            if let result = match(child, path: rest, captures: &captures) { return result }
            captures.removeLast()
        }
        for partial in node.partials {
            if capture(segment, literals: partial.literals, into: &captures),
                let result = match(partial.node, path: rest, captures: &captures) {
                return result
            }
            captures.removeLast(captures.count - count)
        }
        return node.catchall
    }

    /// A template with N captures has N + 1 literals, including its prefix and suffix.
    private func capture(_ segment: String, literals: [String], into captures: inout [Substring]) -> Bool {
        guard let prefix = literals.first, segment.hasPrefix(prefix) else { return false }
        var remaining = segment.dropFirst(prefix.count)
        for literal in literals.dropFirst() {
            if literal.isEmpty {
                captures.append(remaining)
                return true
            }
            guard let range = remaining.range(of: literal, options: .backwards) else { return false }
            captures.append(remaining[..<range.lowerBound])
            remaining = remaining[range.upperBound...]
        }
        return remaining.isEmpty
    }
}
