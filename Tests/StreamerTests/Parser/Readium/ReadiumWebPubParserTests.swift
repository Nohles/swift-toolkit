//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import Foundation
import ReadiumShared
@testable import ReadiumStreamer
import Testing

struct ReadiumWebPubParserTests {
    let fixtures = Fixtures()
    let parser: ReadiumWebPubParser

    init() {
        parser = ReadiumWebPubParser(pdfFactory: DefaultPDFDocumentFactory(), httpClient: DefaultHTTPClient())
    }

    struct Refusal {
        @Test func refusesNonReadiumWebPub() async throws {
            let parser = ReadiumWebPubParser(pdfFactory: DefaultPDFDocumentFactory(), httpClient: DefaultHTTPClient())
            let asset: Asset = try await .container(ZIPArchiveOpener().open(
                resource: FileResource(file: Fixtures().url(for: "audiotest.zab")),
                format: Format(specifications: .zip, .informalAudiobook, mediaType: .zab, fileExtension: "zab")
            ).get())

            let result = await parser.parse(asset: asset, warnings: nil)
            guard case .failure(.formatNotSupported) = result else {
                Issue.record("Expected formatNotSupported")
                return
            }
        }
    }

    struct Manifest {
        let fixtures = Fixtures()
        let parser: ReadiumWebPubParser

        init() {
            parser = ReadiumWebPubParser(pdfFactory: DefaultPDFDocumentFactory(), httpClient: DefaultHTTPClient())
        }

        @Test func acceptsAudiobookManifest() async throws {
            let asset: Asset = .resource(ResourceAsset(
                resource: FileResource(file: fixtures.url(for: "flatland.json")),
                format: Format(specifications: .json, .rwpm, mediaType: .readiumWebPubManifest, fileExtension: "json")
            ))
            let builder = try await parser.parse(asset: asset, warnings: nil).get()
            #expect(builder.build().metadata.title == "Flatland")
        }
    }

    struct Package {
        let fixtures = Fixtures()
        let parser: ReadiumWebPubParser

        init() {
            parser = ReadiumWebPubParser(pdfFactory: DefaultPDFDocumentFactory(), httpClient: DefaultHTTPClient())
        }

        @Test func acceptsPackage() async throws {
            let asset = try await packageAsset(fixtures: fixtures)
            let builder = try await parser.parse(asset: asset, warnings: nil).get()
            #expect(builder.build().metadata.title != nil)
        }

        @Test func stripsSelfLinkFromPackagedPublication() async throws {
            let asset = try await packageAsset(fixtures: fixtures)
            let publication = try await parser.parse(asset: asset, warnings: nil).get().build()
            #expect(publication.linkWithRel(.self) == nil)
        }
    }

    struct StreamedEPUB {
        let fixtures = Fixtures()

        @Test func keepsSelfLinkAndUsesWebPositionsService() async throws {
            let stub = StubHTTPClient(resources: [
                "https://example.org/pub/~readium/positions.json": positionsJSON,
                "https://example.org/pub/OPS/chapter01.xhtml": "<html><body>Chapter 1</body></html>",
                "https://example.org/pub/OPS/chapter02.xhtml": "<html><body>Chapter 2</body></html>",
            ])
            let parser = ReadiumWebPubParser(pdfFactory: DefaultPDFDocumentFactory(), httpClient: stub)
            let asset: Asset = .resource(ResourceAsset(
                resource: FileResource(file: fixtures.url(for: "streamed-epub.json")),
                format: Format(specifications: .json, .rwpm, mediaType: .readiumWebPubManifest, fileExtension: "json")
            ))

            let publication = try await parser.parse(asset: asset, warnings: nil).get().build()

            #expect(publication.conforms(to: .epub))
            #expect(publication.linkWithRel(.self) != nil)
            #expect(publication.baseURL?.string == "https://example.org/pub/")
            #expect(publication.findService(EPUBPositionsService.self) == nil)
            #expect(publication.findService(ContentSearchService.self) == nil)
            #expect(publication.findService(WebPositionsService.self) != nil)

            let chapter = try #require(publication.get(publication.readingOrder[0]))
            let chapterData = try await chapter.read().get()
            #expect(!chapterData.isEmpty)

            let positions = try await publication.positions().get()
            #expect(!positions.isEmpty)
        }
    }
}

private func packageAsset(fixtures: Fixtures) async throws -> Asset {
    try await .container(ZIPArchiveOpener().open(
        resource: FileResource(file: fixtures.url(for: "audiotest.lcpa")),
        format: Format(specifications: .zip, .rpf, .lcp, mediaType: .lcpProtectedAudiobook, fileExtension: "lcpa")
    ).get())
}

private let positionsJSON = """
{
    "total": 3,
    "positions": [
        {
            "href": "OPS/chapter01.xhtml",
            "type": "application/xhtml+xml",
            "locations": { "position": 1, "progression": 0 }
        },
        {
            "href": "OPS/chapter01.xhtml",
            "type": "application/xhtml+xml",
            "locations": { "position": 2, "progression": 0.5 }
        },
        {
            "href": "OPS/chapter02.xhtml",
            "type": "application/xhtml+xml",
            "locations": { "position": 3, "progression": 0 }
        }
    ]
}
"""

/// HTTP client stub serving fixed responses for known URLs.
private final class StubHTTPClient: HTTPClient, @unchecked Sendable {
    private let resources: [String: String]

    init(resources: [String: String]) {
        self.resources = resources
    }

    func stream(
        request: any HTTPRequestConvertible,
        consume: @escaping (Data, Double?) -> HTTPResult<Void>
    ) async -> HTTPResult<HTTPResponse> {
        guard case let .success(httpRequest) = request.httpRequest() else {
            return .failure(.malformedRequest(url: nil))
        }

        guard let body = resources[httpRequest.url.string] else {
            return .failure(.unreachable(URLError(.fileDoesNotExist)))
        }

        let data = Data(body.utf8)
        let result = consume(data, 1.0)
        if case let .failure(error) = result {
            return .failure(error)
        }

        return .success(HTTPResponse(
            request: httpRequest,
            url: httpRequest.url,
            status: .ok,
            headers: [:],
            mediaType: nil,
            body: data
        ))
    }
}
