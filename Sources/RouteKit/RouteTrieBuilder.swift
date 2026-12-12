/// Mutate only during registration. Each build produces an independent snapshot.
final class RouteTrieBuilder<Output> {
    typealias Endpoint = RouteTrieNode<Output>.Endpoint

    final class Node {
        var constants: [String: Node] = [:]
        var wildcard: Node?
        var partials: [(literals: [String], node: Node)] = []
        var catchall: Endpoint?
        var endpoint: Endpoint?
    }

    private let root = Node()

    func build() -> RouteTrie<Output> {
        RouteTrie(root: RouteTrieNode(root))
    }

    /// Returns the previous output on conflict, keeping the first registration.
    func register(_ output: Output, at path: [RoutePathComponent]) -> Output? {
        var node = root
        var names: [String?] = []
        for component in path {
            switch component {
            case .constant(let value):
                if let child = node.constants[value] {
                    node = child
                } else {
                    let child = Node()
                    node.constants[value] = child
                    node = child
                }
            case .parameter, .anything:
                if case .parameter(let name) = component {
                    names.append(name)
                } else {
                    names.append(nil)
                }
                let child = node.wildcard ?? Node()
                node.wildcard = child
                node = child
            case .partial(let partial):
                names.append(contentsOf: partial.names)
                if let existing = node.partials.first(where: { $0.literals == partial.literals }) {
                    node = existing.node
                } else {
                    let child = Node()
                    node.partials.append((partial.literals, child))
                    node = child
                }
            case .catchall:
                if let existing = node.catchall { return existing.output }
                node.catchall = Endpoint(output: output, names: names)
                return nil
            }
        }
        if let existing = node.endpoint { return existing.output }
        node.endpoint = Endpoint(output: output, names: names)
        return nil
    }
}
