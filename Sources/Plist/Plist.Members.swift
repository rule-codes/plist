extension Plist {

    struct Members {
        private(set) var list: [(key: Swift.String, value: Plist.Value)] = []
        private var places: [Swift.String: Int] = [:]
    }
}

extension Plist.Members {
    mutating func set(_ key: Swift.String, _ value: Plist.Value) {
        if let place = places[key] {
            list[place].value = value
        } else {
            places[key] = list.count
            list.append((key: key, value: value))
        }
    }
}
