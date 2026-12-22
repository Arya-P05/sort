import Foundation
import PhotoSortCore

enum LibrarySourceKind: String, Sendable {
    case photos
    case drive
}

protocol MediaLibrarySource: Sendable {
    var kind: LibrarySourceKind { get }
    var isAvailable: Bool { get }
}

struct PhotosLibrarySource: MediaLibrarySource {
    let kind: LibrarySourceKind = .photos
    let isAvailable: Bool = true
}

/// Optional remote source. Kept as a stub so Photos stays the first-class library.
struct DriveLibrarySource: MediaLibrarySource {
    let kind: LibrarySourceKind = .drive
    let isAvailable: Bool = false
}
