//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import Foundation

/// Fetches the position list from a remote Readium positions web service declared
/// in the manifest.
///
/// https://readium.org/kotlin-toolkit/latest/api/readium/readium-shared/org.readium.r2.shared.publication.services/-web-positions-service/
public actor WebPositionsService: PositionsService {
    public static func makeFactory() -> PositionsServiceFactory {
        { context in
            guard context.manifest.links.firstWithMediaType(.readiumPositions) != nil else {
                return nil
            }
            return WebPositionsService(
                readingOrder: context.manifest.readingOrder,
                positionsLink: context.manifest.links.firstWithMediaType(.readiumPositions)!,
                container: context.container
            )
        }
    }

    private let readingOrder: [Link]
    private let positionsLink: Link
    private let container: Container

    private var _positionsByReadingOrder: ReadResult<[[Locator]]>?

    init(
        readingOrder: [Link],
        positionsLink: Link,
        container: Container
    ) {
        self.readingOrder = readingOrder
        self.positionsLink = positionsLink
        self.container = container
    }

    public func positionsByReadingOrder() async -> ReadResult<[[Locator]]> {
        if _positionsByReadingOrder == nil {
            _positionsByReadingOrder = await fetchPositionsByReadingOrder()
        }
        return _positionsByReadingOrder!
    }

    private func fetchPositionsByReadingOrder() async -> ReadResult<[[Locator]]> {
        guard let resource = container[positionsLink.url()] else {
            return .failure(.decoding("Positions list not found at \(positionsLink.href)"))
        }

        return await resource.read()
            .asJSONObjectValue()
            .map { json -> [[Locator]] in
                let positions: [Locator] = json["positions"]?.decode() ?? []
                let positionsByResource = Dictionary(grouping: positions, by: \.href)
                return readingOrder.map { positionsByResource[$0.url()] ?? [] }
            }
    }
}
