//
//  PreferencesView.swift
//  Folder_Spacer
//
//  Praw 스타일 환경설정 UI
//

import SwiftUI

struct PreferencesView: View {
    @StateObject private var settings = AppSettings.shared
    @State private var hoveredSection: String? = nil

    // 임시 설정값 (적용 버튼 누르기 전까지는 실제 설정에 반영되지 않음)
    @State private var tempViewMode: ViewMode = .list
    @State private var tempSortMode: SortMode = .name
    @State private var tempShowPathBar: Bool = true
    @State private var tempShowHiddenFiles: Bool = false
    @State private var tempLaunchAtLogin: Bool = false
    @State private var tempFolderDisplayMode: FolderDisplayMode = .single

    // 변경사항 체크
    private var hasChanges: Bool {
        tempViewMode != settings.viewMode || tempSortMode != settings.sortMode
            || tempShowPathBar != settings.showPathBar
            || tempShowHiddenFiles != settings.showHiddenFiles
            || tempLaunchAtLogin != settings.launchAtLogin
            || tempFolderDisplayMode != settings.folderDisplayMode
    }

    var body: some View {
        ZStack {
            // 배경
            Color(NSColor.controlBackgroundColor)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                // 헤더
                headerView

                Divider()
                    .background(Color.gray.opacity(0.3))

                // 설정 영역
                ScrollView(showsIndicators: false) {
                    VStack(spacing: 12) {
                        // 보기 설정
                        viewSettingsCard

                        // 일반 설정
                        generalSettingsCard

                        // 정보
                        infoCard
                    }
                    .padding(16)
                    .padding(.bottom, 60)  // 하단 버튼 공간 확보
                }

                // 적용/취소 버튼
                actionButtons
            }
        }
        .frame(width: 480, height: 700)
        .onAppear {
            loadCurrentSettings()
        }
    }

    // 현재 설정값을 임시 변수로 로드
    private func loadCurrentSettings() {
        tempViewMode = settings.viewMode
        tempSortMode = settings.sortMode
        tempShowPathBar = settings.showPathBar
        tempShowHiddenFiles = settings.showHiddenFiles
        tempLaunchAtLogin = settings.launchAtLogin
        tempFolderDisplayMode = settings.folderDisplayMode
    }

    // 적용 버튼 액션
    private func applyChanges() {
        settings.viewMode = tempViewMode
        settings.sortMode = tempSortMode
        settings.showPathBar = tempShowPathBar
        settings.showHiddenFiles = tempShowHiddenFiles
        settings.launchAtLogin = tempLaunchAtLogin
        settings.folderDisplayMode = tempFolderDisplayMode
    }

    // 취소 버튼 액션
    private func cancelChanges() {
        loadCurrentSettings()
    }

    // 적용/취소 버튼
    private var actionButtons: some View {
        HStack(spacing: 12) {
            Button(action: cancelChanges) {
                Text("취소")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(Color(NSColor.controlBackgroundColor))
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .stroke(Color.gray.opacity(0.3), lineWidth: 1)
                            )
                    )
            }
            .buttonStyle(.plain)
            .disabled(!hasChanges)
            .opacity(hasChanges ? 1.0 : 0.5)

            Button(action: applyChanges) {
                Text("적용")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 8)
                            .fill(hasChanges ? Color.blue : Color.gray)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!hasChanges)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(NSColor.windowBackgroundColor))
        .overlay(
            Rectangle()
                .frame(height: 1)
                .foregroundColor(Color.gray.opacity(0.2)),
            alignment: .top
        )
    }

    // MARK: - Header
    private var headerView: some View {
        HStack(spacing: 12) {
            // 앱 아이콘
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.blue.opacity(0.8), Color.blue],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44, height: 44)
                    .shadow(color: Color.blue.opacity(0.3), radius: 6, x: 0, y: 2)

                Image(systemName: "folder.fill")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundColor(.white)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text("Folder Spacer")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .foregroundColor(.primary)

                Text("폴더 내용 Quick Look 미리보기")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
            }

            Spacer()

            // 버전 뱃지
            Text("v1.1")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(Color.blue.opacity(0.8))
                )
        }
        .padding(16)
    }

    // MARK: - View Settings Card
    private var viewSettingsCard: some View {
        PrawCard(
            title: "보기 설정",
            icon: "eye.fill",
            iconColor: .blue,
            isHovered: hoveredSection == "view"
        ) {
            VStack(spacing: 12) {
                // 미리보기 모드와 정렬 기준을 한 줄에
                HStack(spacing: 12) {
                    // 미리보기 모드
                    VStack(alignment: .leading, spacing: 6) {
                        Label {
                            Text("미리보기 모드")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                        } icon: {
                            Image(systemName: "rectangle.grid.1x2")
                                .font(.system(size: 10))
                                .foregroundColor(.blue)
                        }

                        Picker("", selection: $tempViewMode) {
                            ForEach(ViewMode.allCases, id: \.self) { mode in
                                Label(mode.rawValue, systemImage: mode.systemImage)
                                    .tag(mode)
                            }
                        }
                        .labelsHidden()
                    }
                    .frame(maxWidth: .infinity)

                    // 정렬 기준
                    VStack(alignment: .leading, spacing: 6) {
                        Label {
                            Text("정렬 기준")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(.secondary)
                        } icon: {
                            Image(systemName: "arrow.up.arrow.down")
                                .font(.system(size: 10))
                                .foregroundColor(.blue)
                        }

                        Picker("", selection: $tempSortMode) {
                            ForEach(SortMode.allCases, id: \.self) { mode in
                                Text(mode.rawValue).tag(mode)
                            }
                        }
                        .labelsHidden()
                    }
                    .frame(maxWidth: .infinity)
                }

                Divider()
                    .background(Color.gray.opacity(0.2))

                // 폴더 표시 방식
                VStack(alignment: .leading, spacing: 6) {
                    Label {
                        Text("폴더 표시 방식")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(.secondary)
                    } icon: {
                        Image(systemName: "folder.badge.gearshape")
                            .font(.system(size: 10))
                            .foregroundColor(.purple)
                    }

                    Picker("", selection: $tempFolderDisplayMode) {
                        ForEach(FolderDisplayMode.allCases, id: \.self) { mode in
                            Label {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(mode.rawValue)
                                        .font(.system(size: 12, weight: .medium))
                                    Text(mode.description)
                                        .font(.system(size: 10))
                                        .foregroundColor(.secondary)
                                }
                            } icon: {
                                Image(systemName: mode.systemImage)
                            }
                            .tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
                }

                Divider()
                    .background(Color.gray.opacity(0.2))

                // 경로 바 표시
                PrawToggle(
                    isOn: $tempShowPathBar,
                    icon: "link",
                    title: "경로 바 표시",
                    description: "폴더 경로를 하단에 표시합니다"
                )

                Divider()
                    .background(Color.gray.opacity(0.2))

                // 숨김 파일 표시
                PrawToggle(
                    isOn: $tempShowHiddenFiles,
                    icon: "eye.slash",
                    title: "숨김 파일 표시",
                    description: "점(.)으로 시작하는 파일 표시"
                )
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.2)) {
                hoveredSection = hovering ? "view" : nil
            }
        }
    }

    // MARK: - General Settings Card
    private var generalSettingsCard: some View {
        PrawCard(
            title: "일반",
            icon: "gearshape.fill",
            iconColor: .purple,
            isHovered: hoveredSection == "general"
        ) {
            PrawToggle(
                isOn: $tempLaunchAtLogin,
                icon: "power",
                title: "로그인 시 자동 실행",
                description: "macOS 시작 시 Folder Spacer가 자동으로 실행됩니다"
            )
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.2)) {
                hoveredSection = hovering ? "general" : nil
            }
        }
    }

    // MARK: - Info Card
    private var infoCard: some View {
        PrawCard(
            title: "정보",
            icon: "info.circle.fill",
            iconColor: .green,
            isHovered: hoveredSection == "info"
        ) {
            VStack(spacing: 16) {
                InfoRow(
                    icon: "number",
                    title: "버전",
                    value: "1.1.0"
                )

                Divider()
                    .background(Color.gray.opacity(0.2))

                InfoRow(
                    icon: "keyboard",
                    title: "사용 방법",
                    value: "Finder에서 폴더 선택 후 스페이스바"
                )

                Divider()
                    .background(Color.gray.opacity(0.2))

                InfoRow(
                    icon: "apple.logo",
                    title: "지원",
                    value: "macOS 26.0 이상"
                )
            }
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.2)) {
                hoveredSection = hovering ? "info" : nil
            }
        }
    }
}

// MARK: - Praw Card Component
struct PrawCard<Content: View>: View {
    let title: String
    let icon: String
    let iconColor: Color
    let isHovered: Bool
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // 카드 헤더
            HStack(spacing: 8) {
                ZStack {
                    Circle()
                        .fill(iconColor.opacity(0.15))
                        .frame(width: 28, height: 28)

                    Image(systemName: icon)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(iconColor)
                }

                Text(title)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.primary)

                Spacer()
            }

            // 카드 콘텐츠
            content
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(Color(NSColor.controlBackgroundColor))
                .shadow(
                    color: Color.black.opacity(isHovered ? 0.12 : 0.06),
                    radius: isHovered ? 12 : 6,
                    x: 0,
                    y: isHovered ? 4 : 2
                )
        )
        .scaleEffect(isHovered ? 1.01 : 1.0)
        .animation(.easeInOut(duration: 0.2), value: isHovered)
    }
}

// MARK: - Praw Toggle Component
struct PrawToggle: View {
    @Binding var isOn: Bool
    let icon: String
    let title: String
    let description: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(.blue)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.primary)

                Text(description)
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Toggle("", isOn: $isOn)
                .toggleStyle(.switch)
                .labelsHidden()
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isOn ? Color.blue.opacity(0.05) : Color.clear)
        )
    }
}

// MARK: - Info Row Component
struct InfoRow: View {
    let icon: String
    let title: String
    let value: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(.blue)
                .frame(width: 24)

            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(.secondary)

            Spacer()

            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.primary)
        }
    }
}

#Preview {
    PreferencesView()
}
