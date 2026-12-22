import XCTest
@testable import PhotoSortCore

final class FaceClustererTests: XCTestCase {
    func testNearbyVectorsShareACluster() {
        let samples = [
            FaceSample(id: "f1", assetID: "a1", vector: [1, 0, 0]),
            FaceSample(id: "f2", assetID: "a2", vector: [0.98, 0.05, 0]),
            FaceSample(id: "f3", assetID: "a3", vector: [0, 1, 0])
        ]
        let clusterer = FaceClusterer.cluster(samples: samples, threshold: 0.2)
        XCTAssertEqual(clusterer.clusterID(containingFace: "f1"), clusterer.clusterID(containingFace: "f2"))
        XCTAssertNotEqual(clusterer.clusterID(containingFace: "f1"), clusterer.clusterID(containingFace: "f3"))
        XCTAssertEqual(clusterer.summaries().count, 2)
    }

    func testDistantVectorsStaySeparate() {
        var clusterer = FaceClusterer(threshold: 0.1)
        let first = clusterer.assign(FaceSample(id: "f1", assetID: "a1", vector: [1, 0]))
        let second = clusterer.assign(FaceSample(id: "f2", assetID: "a2", vector: [0, 1]))
        XCTAssertNotEqual(first, second)
    }

    func testCosineDistanceIdenticalIsZero() {
        XCTAssertEqual(FaceClusterer.cosineDistance([0.2, 0.4, 0.6], [0.2, 0.4, 0.6]), 0, accuracy: 0.0001)
    }

    func testCosineDistanceOrthogonalIsOne() {
        XCTAssertEqual(FaceClusterer.cosineDistance([1, 0], [0, 1]), 1, accuracy: 0.0001)
    }

    func testReassigningSameFaceIsStable() {
        var clusterer = FaceClusterer(threshold: 0.3)
        let sample = FaceSample(id: "f1", assetID: "a1", vector: [0.3, 0.7])
        let first = clusterer.assign(sample)
        let second = clusterer.assign(sample)
        XCTAssertEqual(first, second)
        XCTAssertEqual(clusterer.summaries().first?.memberCount, 1)
    }

    func testExemplarMatchingGroupsSamePersonAcrossSlightDrift() {
        var clusterer = FaceClusterer(threshold: 0.18)
        clusterer.assign(FaceSample(id: "a1#0", assetID: "a1", vector: [1, 0, 0], quality: 0.4))
        clusterer.assign(FaceSample(id: "a2#0", assetID: "a2", vector: [0.97, 0.08, 0], quality: 0.6))
        clusterer.assign(FaceSample(id: "a3#0", assetID: "a3", vector: [0.94, 0.12, 0.02], quality: 0.9))
        XCTAssertEqual(clusterer.clusterID(containingFace: "a1#0"), clusterer.clusterID(containingFace: "a3#0"))
        XCTAssertEqual(clusterer.photoCount(for: clusterer.clusterID(containingFace: "a1#0")!), 3)
    }

    func testSummariesRequireTwoPhotosOnceLibraryIsLarge() {
        var clusterer = FaceClusterer(threshold: 0.2)
        clusterer.assign(FaceSample(id: "a1#0", assetID: "a1", vector: [1, 0, 0], quality: 0.8))
        clusterer.assign(FaceSample(id: "a2#0", assetID: "a2", vector: [0.99, 0.02, 0], quality: 0.7))
        clusterer.assign(FaceSample(id: "solo#0", assetID: "solo", vector: [0, 1, 0], quality: 0.9))

        let smallLibrary = clusterer.summaries(libraryPhotoCount: 12)
        XCTAssertEqual(smallLibrary.count, 2)

        let largeLibrary = clusterer.summaries(libraryPhotoCount: 80)
        XCTAssertEqual(largeLibrary.count, 1)
        XCTAssertEqual(largeLibrary.first?.memberCount, 2)
        XCTAssertEqual(largeLibrary.first?.representativeAssetID, "a1")
    }

    func testHigherQualityFaceBecomesRepresentative() {
        var clusterer = FaceClusterer(threshold: 0.2)
        let clusterID = clusterer.assign(FaceSample(id: "a1#0", assetID: "a1", vector: [1, 0], quality: 0.3))
        clusterer.assign(FaceSample(id: "a2#0", assetID: "a2", vector: [0.99, 0.01], quality: 0.95))
        XCTAssertEqual(clusterer.summaries().first?.representativeAssetID, "a2")
        XCTAssertTrue(clusterer.shouldReplaceRepresentative(clusterID: clusterID, quality: 0.99))
        XCTAssertFalse(clusterer.shouldReplaceRepresentative(clusterID: clusterID, quality: 0.5))
    }
}
