//
//  AppDelegate.swift
//  Folder_Spacer
//
//  메뉴바 아이콘 관리
//

import Cocoa
import SwiftUI

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?
    private var preferencesWindow: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        print("🚀 [AppDelegate] applicationDidFinishLaunching 시작")

        // 메인 스레드에서 약간 지연 후 실행 (macOS 렌더링 타이밍 문제 해결)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            self?.setupMenuBar()
        }

        // 메인 윈도우 숨기기
        NSApp.windows.forEach { $0.close() }
        print("🪟 [AppDelegate] 메인 윈도우 숨김 완료")
    }

    private func setupMenuBar() {
        print("🎯 [AppDelegate] setupMenuBar 시작")

        // 메뉴바 아이콘 생성
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        print("📌 [AppDelegate] statusItem 생성: \(statusItem != nil ? "성공" : "실패")")

        if let button = statusItem?.button {
            print("🔘 [AppDelegate] button 접근 성공")

            // SF Symbol 이미지 사용 (가장 안정적인 방법)
            if let image = NSImage(
                systemSymbolName: "folder.fill", accessibilityDescription: "Folder Spacer")
            {
                image.isTemplate = true  // 다크모드 자동 대응
                button.image = image
                print("🖼️ [AppDelegate] SF Symbol 이미지 설정 완료")
            } else {
                // SF Symbol 실패 시 폴백: 텍스트 사용
                button.title = "📁"
                print("📝 [AppDelegate] 폴백: 텍스트 설정")
            }

            // 버튼 강제 렌더링
            button.needsDisplay = true
            print("🎨 [AppDelegate] 버튼 렌더링 완료")
        } else {
            print("❌ [AppDelegate] button 접근 실패!")
        }

        // NSMenu 설정 (macOS 표준 방식)
        let menu = NSMenu()
        menu.autoenablesItems = false  // 수동 제어

        let preferencesItem = NSMenuItem(
            title: "환경설정...",
            action: #selector(showPreferences),
            keyEquivalent: ","
        )
        preferencesItem.target = self
        preferencesItem.isEnabled = true
        menu.addItem(preferencesItem)
        print("📝 [AppDelegate] 환경설정 메뉴 추가")

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(
            title: "종료",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )
        quitItem.isEnabled = true
        menu.addItem(quitItem)
        print("🚪 [AppDelegate] 종료 메뉴 추가")

        statusItem?.menu = menu
        print("✅ [AppDelegate] 메뉴 설정 완료!")

        // 메뉴바 강제 갱신
        statusItem?.button?.window?.display()
        NSStatusBar.system.removeStatusItem(statusItem!)
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem?.button?.image = NSImage(
            systemSymbolName: "folder.fill", accessibilityDescription: nil)
        statusItem?.button?.image?.isTemplate = true
        statusItem?.menu = menu

        print("🎉 [AppDelegate] 메뉴바 설정 완전히 완료!")
    }

    @objc func showPreferences() {
        print("🖱️ [AppDelegate] showPreferences 호출됨!")

        if let window = preferencesWindow {
            print("📂 [AppDelegate] 기존 창 재사용")
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
        } else {
            print("🆕 [AppDelegate] 새 창 생성")

            // 실제 PreferencesView 사용
            let preferencesView = PreferencesView()
            let hostingController = NSHostingController(rootView: preferencesView)

            let window = NSWindow(contentViewController: hostingController)
            window.title = "Folder Spacer 환경설정"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.setContentSize(NSSize(width: 480, height: 360))
            window.center()

            preferencesWindow = window
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)

            print("✅ [AppDelegate] 환경설정 창 표시 완료")
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool)
        -> Bool
    {
        showPreferences()
        return true
    }
}
