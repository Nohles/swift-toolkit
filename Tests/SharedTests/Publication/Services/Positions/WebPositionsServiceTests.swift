//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

@testable import ReadiumShared
import Testing

struct WebPositionsServiceTests {
    struct Factory {
        @Test func returnsNilWithoutPositionsLink() {
            let context = PublicationServiceContext(
                publication: Weak<Publication>(),
                manifest: Manifest(
                    metadata: Metadata(title: "Test"),
                    readingOrder: [Link(href: "chap1.xhtml", mediaType: .xhtml)]
                ),
                container: EmptyContainer()
            )

            #expect(WebPositionsService.makeFactory()(context) == nil)
        }

        @Test func returnsServiceWhenPositionsLinkPresent() {
            let context = makeWebPositionsContext()
            #expect(WebPositionsService.makeFactory()(context) != nil)
        }
    }

    struct Positions {
        @Test func groupsPositionsByReadingOrder() async throws {
            let publication = makeWebPositionsPublication()
            let positionsByReadingOrder = try await publication.positionsByReadingOrder().get()

            #expect(positionsByReadingOrder.count == 2)
            #expect(positionsByReadingOrder[0].count == 2)
            #expect(positionsByReadingOrder[1].count == 1)
            #expect(positionsByReadingOrder[0][0].locations.position == 1)
            #expect(positionsByReadingOrder[1][0].locations.position == 3)
        }

        @Test func flattensPositions() async throws {
            let publication = makeWebPositionsPublication()
            let positions = try await publication.positions().get()
            #expect(positions.count == 3)
        }
    }
}

private func makeWebPositionsContext() -> PublicationServiceContext {
    PublicationServiceContext(
        publication: Weak<Publication>(),
        manifest: Manifest(
            metadata: Metadata(title: "Test"),
            links: [
                Link(href: "~readium/positions.json", mediaType: .readiumPositions),
            ],
            readingOrder: [
                Link(href: "OPS/chapter01.xhtml", mediaType: .xhtml),
                Link(href: "OPS/chapter02.xhtml", mediaType: .xhtml),
            ]
        ),
        container: makeWebPositionsContainer()
    )
}

private func makeWebPositionsPublication() -> Publication {
    let context = makeWebPositionsContext()
    return Publication(
        manifest: context.manifest,
        container: context.container,
        servicesBuilder: PublicationServicesBuilder(positions: WebPositionsService.makeFactory())
    )
}

private func makeWebPositionsContainer() -> Container {
    let positionsHREF = AnyURL(string: "~readium/positions.json")!
    return SingleResourceContainer(
        resource: DataResource(string: """
        {
            "total": 3,
            "positions": [
                {
                    "href": "OPS/chapter01.xhtml",
                    "type": "application/xhtml+xml",
                    "locations": { "position": 1 }
                },
                {
                    "href": "OPS/chapter01.xhtml",
                    "type": "application/xhtml+xml",
                    "locations": { "position": 2 }
                },
                {
                    "href": "OPS/chapter02.xhtml",
                    "type": "application/xhtml+xml",
                    "locations": { "position": 3 }
                }
            ]
        }
        """),
        at: positionsHREF
    )
}

private struct EmptyContainer: Container {
    let sourceURL: AbsoluteURL? = nil
    let entries: Set<AnyURL> = []

    subscript(url: any URLConvertible) -> (any Resource)? { nil }
}
