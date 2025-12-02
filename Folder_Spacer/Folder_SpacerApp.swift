//
//  Folder_SpacerApp.swift
//  Folder_Spacer
//
//  Created by Macintosh on 12/2/25.
//

import SwiftUI
import SwiftData
import UniformTypeIdentifiers

@main
struct Folder_SpacerApp: App {
    var body: some Scene {
        DocumentGroup(editing: .itemDocument, migrationPlan: Folder_SpacerMigrationPlan.self) {
            ContentView()
        }
    }
}

extension UTType {
    static var itemDocument: UTType {
        UTType(importedAs: "com.example.item-document")
    }
}

struct Folder_SpacerMigrationPlan: SchemaMigrationPlan {
    static var schemas: [VersionedSchema.Type] = [
        Folder_SpacerVersionedSchema.self,
    ]

    static var stages: [MigrationStage] = [
        // Stages of migration between VersionedSchema, if required.
    ]
}

struct Folder_SpacerVersionedSchema: VersionedSchema {
    static var versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] = [
        Item.self,
    ]
}
