//
//  ContentView.swift
//  Folder_Spacer
//
//  Quick Look Extension 안내 화면
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        VStack(spacing: 30) {
            Image(systemName: "folder.fill.badge.plus")
                .font(.system(size: 80))
                .foregroundColor(.blue)

            VStack(spacing: 12) {
                Text("Folder Spacer")
                    .font(.largeTitle)
                    .fontWeight(.bold)

                Text("폴더 내용 Quick Look 미리보기")
                    .font(.title3)
                    .foregroundColor(.secondary)
            }

            Divider()
                .frame(width: 400)

            VStack(alignment: .leading, spacing: 16) {
                Text("사용 방법")
                    .font(.headline)

                InstructionRow(
                    number: "1",
                    text: "Finder에서 폴더를 선택합니다"
                )

                InstructionRow(
                    number: "2",
                    text: "스페이스바를 누릅니다"
                )

                InstructionRow(
                    number: "3",
                    text: "폴더 내용이 Quick Look 창에 표시됩니다"
                )
            }
            .padding()
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(.controlBackgroundColor))
            )

            VStack(spacing: 8) {
                HStack {
                    Image(systemName: "info.circle")
                        .foregroundColor(.blue)
                    Text("Quick Look Extension이 활성화되었습니다")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Text("이 앱을 닫아도 Quick Look 기능은 계속 작동합니다")
                    .font(.caption2)
                    .foregroundColor(.secondary)
            }
        }
        .frame(width: 500, height: 550)
        .padding(40)
    }
}

struct InstructionRow: View {
    let number: String
    let text: String

    var body: some View {
        HStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.blue)
                    .frame(width: 32, height: 32)

                Text(number)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
            }

            Text(text)
                .font(.body)
        }
    }
}

#Preview {
    ContentView()
}
