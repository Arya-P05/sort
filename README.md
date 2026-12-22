# Library

Native iOS app for sorting, grouping, and clearing photos and videos from the iPhone Photos library.

## Open in Xcode

1. Open `PhotoSort.xcodeproj` in Xcode 15 or later.
2. Select the **PhotoSort** target.
3. Under **Signing & Capabilities**, set **Team** to your Personal Team.
4. Connect an iPhone running iOS 17 or later, choose it as the run destination, and press Run.
5. When prompted, allow full Photos access.

The first launch builds a local index in the background. Format, orientation, date, and location-availability filters work immediately. Color, people, place names, and vibe chips fill in as analysis completes.

## Tests

Core filtering, color bucketing, orientation, and clustering logic lives in `Sources/PhotoSortCore` and is covered by `Tests/PhotoSortCoreTests`.

```bash
swift test
```

On a Mac you can also run the **PhotoSortCoreTests** scheme from Xcode.
