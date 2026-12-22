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
}
