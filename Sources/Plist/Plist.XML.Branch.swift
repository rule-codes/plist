internal import XML

extension Plist.XML {

    struct Branch {
        private let isDictionary: Bool
        private var elements: ArraySlice<Plist.Value>
        private var members: ArraySlice<(key: String, value: Plist.Value)>
        var children: [XML] = []

        init(array elements: [Plist.Value]) {
            self.isDictionary = false
            self.elements = elements[...]
            self.members = []
        }

        init(dictionary members: [(key: String, value: Plist.Value)]) {
            self.isDictionary = true
            self.elements = []
            self.members = members[...]
        }
    }
}

extension Plist.XML.Branch {
    mutating func next() -> Plist.Value? {
        guard isDictionary else { return elements.popFirst() }
        guard let member = members.popFirst() else { return nil }
        children.append(XML.element("key", text: member.key))
        return member.value
    }

    var element: XML {
        XML.element(isDictionary ? "dict" : "array", children: children)
    }
}
