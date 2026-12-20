extension Float {

    @inlinable
    public init?(_ plist: Plist) {
        switch plist.raw {
        case .real(let value):
            self = Float(value)

        case .integer(let value):
            self = Float(value)

        default:
            return nil
        }
    }
}
