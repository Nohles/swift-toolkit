//
//  Copyright 2026 Readium Foundation. All rights reserved.
//  Use of this source code is governed by the BSD-style license
//  available in the top-level LICENSE file of the project.
//

import Foundation
import ReadiumNavigator
import ReadiumShared
import UIKit

final class EPUBModule: ReaderFormatModule {
    weak var delegate: ReaderFormatModuleDelegate?

    init(delegate: ReaderFormatModuleDelegate?) {
        self.delegate = delegate
    }

    func supports(_ publication: Publication) -> Bool {
        publication.conforms(to: .epub) || publication.conforms(to: .divina) || publication.readingOrder.allAreHTML
    }

    @MainActor
    func makeReaderViewController(
        for publication: Publication,
        locator: Locator?,
        bookId: Book.Id,
        books: BookRepository,
        bookmarks: BookmarkRepository,
        highlights: HighlightRepository,
        readium: Readium
    ) async throws -> UIViewController {
        await migratePaginatedScrollDefaultIfNeeded()
        let preferencesStore = makePreferencesStore(books: books)
        let epubViewController = try await EPUBViewController(
            publication: publication,
            locator: locator,
            bookId: bookId,
            books: books,
            bookmarks: bookmarks,
            highlights: highlights,
            initialPreferences: preferencesStore.preferences(for: bookId),
            preferencesStore: preferencesStore
        )
        epubViewController.moduleDelegate = delegate
        return epubViewController
    }

    func makePreferencesStore(books: BookRepository) -> AnyUserPreferencesStore<EPUBPreferences> {
        CompositeUserPreferencesStore(
            publicationStore: DatabaseUserPreferencesStore(books: books),
            sharedStore: UserDefaultsUserPreferencesStore(),
            publicationFilter: { $0.filterPublicationPreferences() },
            sharedFilter: { $0.filterSharedPreferences() }
        ).eraseToAnyPreferencesStore()
    }

    /// Resets a persisted global `scroll: true` preference so reflowable EPUBs
    /// default to paginated mode. Users can still enable scroll in settings.
    @MainActor
    private func migratePaginatedScrollDefaultIfNeeded() async {
        let migrationKey = "readium.testapp.epubPaginatedScrollDefaultMigrated"
        guard !UserDefaults.standard.bool(forKey: migrationKey) else { return }
        UserDefaults.standard.set(true, forKey: migrationKey)

        let sharedStore = UserDefaultsUserPreferencesStore<EPUBPreferences>()
        do {
            let placeholderBookId = Book.Id(rawValue: 0)
            var prefs = try await sharedStore.preferences(for: placeholderBookId)
            guard prefs.scroll == true else { return }
            prefs.scroll = nil
            try await sharedStore.savePreferences(prefs, of: placeholderBookId)
        } catch {
            // Ignore migration errors; defaults will still apply when scroll is nil.
        }
    }
}
