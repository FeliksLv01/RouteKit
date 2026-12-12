/// A frozen node. Capture names belong to the winning route, never to shared edges.
final class RouteTrieNode<Output> {
    struct Endpoint {
        let output: Output
        let names: [String?]
    }

    struct Partial {
        let literals: [String]
        let node: RouteTrieNode
    }

    let constants: [String: RouteTrieNode]
    let wildcard: RouteTrieNode?
    let partials: [Partial]
    let catchall: Endpoint?
    let endpoint: Endpoint?

    init(_ node: RouteTrieBuilder<Output>.Node) {
        constants = node.constants.mapValues(RouteTrieNode.init)
        wildcard = node.wildcard.map(RouteTrieNode.init)
        partials = node.partials.map { Partial(literals: $0.literals, node: RouteTrieNode($0.node)) }
            .sorted { $0.literals.count < $1.literals.count }
        catchall = node.catchall
        endpoint = node.endpoint
    }
}
