public import XML

extension Plist {

    public struct Serialize: Sendable {

        @usableFromInline
        internal let plist: Plist

        @usableFromInline
        internal init(_ plist: Plist) {
            self.plist = plist
        }
    }

    @inlinable
    public var serialize: Serialize { Serialize(self) }
}

extension Plist.Serialize {

    @inlinable
    public func callAsFunction(
        format: Plist.Format = .xml,
        layout: XML.Serialize.Layout = .compacted
    ) throws(Plist.Error) -> [UInt8] {
        switch format {
        case .xml:
            return try Plist.XML.serialize(plist, layout: layout)

        case .binary:
            return Plist.Binary.serialize(plist)
        }
    }

    @inlinable
    public func xml(layout: XML.Serialize.Layout = .compacted) throws(Plist.Error) -> String {
        String(decoding: try Plist.XML.serialize(plist, layout: layout), as: UTF8.self)
    }
}

extension Plist.Serialize: Swift.Equatable {}
extension Plist.Serialize: Swift.Hashable {}
