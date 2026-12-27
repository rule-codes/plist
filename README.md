# plist

Use this package when you read or write Apple property lists, in the XML or the binary format, without Foundation.

Class: composition.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/plist", branch: "main")`
- `.product(name: "Plist", package: "plist")`
- `.product(name: "Plist Foundation Integration", package: "plist")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Lazy` here has the same name as the one of guillermomuntaner/Burritos; to use both, write:

`.product(name: "Burritos", package: "Burritos", moduleAliases: ["Lazy": "BurritosLazy"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

Module `XML` here has the same name as the one of apple/swift-mmio, and no alias is known to build both into one app.

## Products

- `Plist` (library)
- `Plist Foundation Integration` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### Plist

- `Plist` (struct)
- `Plist.Binary` (enum)
- `Plist.Error` (enum)
- `Plist.Format` (enum)
- `Plist.Key` (typealias)
- `Plist.ND` (enum)
- `Plist.Serializable` (protocol)
- `Plist.Serialize` (struct)
- `Plist.Value` (enum)
- `Plist.XML` (enum)
