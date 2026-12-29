internal import XML

extension Plist.XML {

    struct Container {
        let isDictionary: Bool
        var children: ArraySlice<W3C.XML.Element>
        var key = ""
        private var elements: [Plist.Value] = []
        private var members = Plist.Members()

        init(array children: [W3C.XML.Element]) {
            self.isDictionary = false
            self.children = children[...]
        }

        init(dictionary children: [W3C.XML.Element]) {
            self.isDictionary = true
            self.children = children[...]
        }
    }
}

extension Plist.XML.Container {
    mutating func take(_ value: Plist.Value) {
        if isDictionary {
            members.set(key, value)
        } else {
            elements.append(value)
        }
    }

    var value: Plist.Value {
        isDictionary ? .dictionary(members.list) : .array(elements)
    }
}
