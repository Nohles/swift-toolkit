//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

@testable import ReadiumNavigator
import ReadiumShared
import Testing

@Suite @MainActor
struct EPUBNavigatorViewModelTests {
    @Test("streamed publications are served through the WebView server for Readium CSS injection")
    func streamedPublicationUsesWebViewServer() {
        let publication = Publication(
            manifest: Manifest(
                metadata: Metadata(title: "Streamed", layout: .reflowable),
                links: [
                    Link(
                        href: "https://example.com/manifest.json",
                        mediaType: .readiumWebPubManifest,
                        rel: .`self`
                    ),
                ],
                readingOrder: [
                    Link(href: "chapter.html", mediaType: .html),
                ]
            )
        )

        #expect(publication.baseURL != nil)

        let viewModel = EPUBNavigatorViewModel(
            publication: publication,
            readingOrder: publication.readingOrder,
            config: EPUBNavigatorViewController.Configuration(
                defaults: EPUBDefaults(scroll: false)
            )
        )

        #expect(viewModel.publicationBaseURL.scheme.rawValue == "readium")
    }
}
