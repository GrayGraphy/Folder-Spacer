//
//  Folder_SpacerApp.swift
//  Folder_Spacer
//
//  메뉴바 앱 진입점
//

import SwiftUI

@main
struct Folder_SpacerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
