//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import ReadiumShared
@testable import ReadiumStreamer
import Testing

/// Smoke tests against live publications from `Publications.json`.
/// Requires network access. Run locally with:
/// `swift test --filter ReadiumWebPubParserIntegrationTests`
@Suite(.serialized)
struct ReadiumWebPubParserIntegrationTests {
    struct EPUB {
        @Test func mobyDick() async throws {
            let manifestURL = "https://publication-server.readium.org/webpub/Z3M6Ly9yZWFkaXVtLXBsYXlncm91bmQtZmlsZXMvZGVtby9tb2J5LWRpY2suZXB1Yg/manifest.json"
            let publication = try await openStreamedManifest(at: manifestURL)

            #expect(publication.conforms(to: .epub))
            #expect(publication.baseURL != nil)
            #expect(publication.linkWithRel(.self) != nil)
            #expect(publication.findService(EPUBPositionsService.self) == nil)
            #expect(publication.findService(WebPositionsService.self) != nil)

            let firstLink = try #require(publication.readingOrder.first)
            let resource = try #require(publication.get(firstLink))
            let data = try await resource.read().get()
            #expect(!data.isEmpty)

            // Fetch the remote positions list directly (one HTTP request) rather
            // than decoding thousands of locators in the simulator.
            let positionsLink = try #require(
                publication.manifest.links.first {
                    $0.href.hasSuffix("positions.json")
                }
            )
            let positionsData = try await #require(publication.get(positionsLink)).read().get()
            #expect(positionsData.count > 10_000)
        }

        @Test func harukoRTL() async throws {
            let manifestURL = "https://publication-server.readium.org/webpub/aHR0cHM6Ly9naXRodWIuY29tL0lEUEYvZXB1YjMtc2FtcGxlcy9yZWxlYXNlcy9kb3dubG9hZC8yMDIzMDcwNC9oYXJ1a28taHRtbC1qcGVnLmVwdWI/manifest.json"
            let publication = try await openStreamedManifest(at: manifestURL)

            #expect(publication.conforms(to: .epub))
            #expect(publication.baseURL != nil)

            let firstLink = try #require(publication.readingOrder.first)
            let resource = try #require(publication.get(firstLink))
            let data = try await resource.read().get()
            #expect(!data.isEmpty)
        }
    }

    struct Audiobook {
        @Test func flatland() async throws {
            let manifestURL = "https://readium.org/webpub-manifest/examples/Flatland/manifest.json"
            let publication = try await openStreamedManifest(at: manifestURL)

            #expect(publication.conforms(to: .audiobook))
            #expect(publication.baseURL != nil)

            let firstLink = try #require(publication.readingOrder.first)
            let resource = try #require(publication.get(firstLink))
            let data = try await resource.read().get()
            #expect(!data.isEmpty)
        }
    }

}

private func openStreamedManifest(at urlString: String) async throws -> Publication {
    let httpClient = DefaultHTTPClient()
    let parser = ReadiumWebPubParser(
        pdfFactory: DefaultPDFDocumentFactory(),
        httpClient: httpClient
    )
    let url = try #require(HTTPURL(string: urlString))
    let asset = try await AssetRetriever(httpClient: httpClient).retrieve(
        url: url,
        hints: FormatHints(mediaType: .readiumWebPubManifest)
    ).get()
    return try await parser.parse(asset: asset, warnings: nil).get().build()
}
