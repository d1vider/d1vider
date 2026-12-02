import Foundation

/// Supplies the raw bytes of a bundled content file.
///
/// An indirection, not ceremony: on Linux and in tests the JSON comes out of the
/// SwiftPM resource bundle, in the shipped app it comes out of the app bundle, and
/// `Catalog` should not have to care which.
public protocol ContentProviding {
    func data(named name: String) throws -> Data
}

public struct BundleContentProvider: ContentProviding {
    public enum Failure: LocalizedError {
        case missing(String)
        public var errorDescription: String? {
            switch self {
            case .missing(let name): "Content file \(name).json is missing from the bundle."
            }
        }
    }

    private let bundle: Bundle

    public init(bundle: Bundle) { self.bundle = bundle }

    public func data(named name: String) throws -> Data {
        guard let url = bundle.url(forResource: name, withExtension: "json") else {
            throw Failure.missing(name)
        }
        return try Data(contentsOf: url)
    }
}

#if SWIFT_PACKAGE
public extension BundleContentProvider {
    /// The package's own resource bundle. Only exists when built by SwiftPM — the
    /// iOS app compiles these sources directly and uses `Bundle.main` instead.
    static var package: BundleContentProvider { BundleContentProvider(bundle: .module) }
}
#endif
