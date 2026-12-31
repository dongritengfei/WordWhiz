import SwiftUI

struct PromptUpdateItem: Identifiable {
    enum Status {
        case new
        case changed
        case unchanged
    }

    let id: String
    let name: String
    let template: String
    let status: Status
    let isSelectedByDefault: Bool

    var isSelectable: Bool { status != .unchanged }
}

struct PromptUpdateView: View {
    let items: [PromptUpdateItem]
    let onApply: ([PromptUpdateItem]) -> Void
    let onSkip: () -> Void

    @State private var selectedIDs: Set<String>

    init(
        items: [PromptUpdateItem],
        onApply: @escaping ([PromptUpdateItem]) -> Void,
        onSkip: @escaping () -> Void
    ) {
        self.items = items
        self.onApply = onApply
        self.onSkip = onSkip
        _selectedIDs = State(initialValue: Set(items.filter { $0.isSelectable && $0.isSelectedByDefault }.map(\.id)))
    }

    private var selectedItems: [PromptUpdateItem] {
        items.filter { $0.isSelectable && selectedIDs.contains($0.id) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("内置指令有更新")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(BrandColors.textPrimary)

                Text("检测到本地已有指令。请选择要用安装包内置内容覆盖或添加的指令，未勾选的保留本地内容。")
                    .font(.system(size: 12))
                    .foregroundColor(BrandColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 16)

            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(items) { item in
                        promptRow(for: item)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }

            Divider()
                .overlay(BrandColors.border)

            HStack {
                Button("保留本地，不覆盖") {
                    onSkip()
                }
                .buttonStyle(.bordered)
                .controlSize(.regular)

                Spacer()

                Button("应用所选 (\(selectedItems.count))") {
                    onApply(selectedItems)
                }
                .buttonStyle(.borderedProminent)
                .tint(BrandColors.accent)
                .controlSize(.regular)
                .disabled(selectedItems.isEmpty)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .background(BrandColors.bgSecondary)
        }
        .frame(width: 580, height: 620)
        .background(BrandColors.bgPanel)
    }

    @ViewBuilder
    private func promptRow(for item: PromptUpdateItem) -> some View {
        let isSelected = selectedIDs.contains(item.id)

        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                if item.isSelectable {
                    Button {
                        if selectedIDs.contains(item.id) {
                            selectedIDs.remove(item.id)
                        } else {
                            selectedIDs.insert(item.id)
                        }
                    } label: {
                        Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                            .font(.system(size: 16))
                            .foregroundColor(isSelected ? BrandColors.accent : BrandColors.textMuted)
                    }
                    .buttonStyle(.plain)
                } else {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(BrandColors.green)
                        .frame(width: 16)
                }

                Text(item.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BrandColors.textPrimary)

                Text(statusText(for: item.status))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(statusColor(for: item.status))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(statusColor(for: item.status).opacity(0.15))
                    .cornerRadius(4)

                Spacer()

                if item.isSelectable {
                    Text(isSelected ? (item.status == .new ? "将添加" : "将覆盖本地") : "保留本地")
                        .font(.system(size: 11))
                        .foregroundColor(BrandColors.textMuted)
                }
            }

            Text(item.template)
                .font(.system(size: 12))
                .foregroundColor(BrandColors.textSecondary)
                .lineSpacing(3)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(BrandColors.bgSecondary)
        .cornerRadius(8)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    item.isSelectable && isSelected ? BrandColors.accent.opacity(0.6) : BrandColors.border,
                    lineWidth: 1
                )
        )
    }

    private func statusText(for status: PromptUpdateItem.Status) -> String {
        switch status {
        case .new: return "安装包新增"
        case .changed: return "与本地不同"
        case .unchanged: return "本地已是最新"
        }
    }

    private func statusColor(for status: PromptUpdateItem.Status) -> Color {
        switch status {
        case .new: return BrandColors.accent
        case .changed: return BrandColors.orange
        case .unchanged: return BrandColors.green
        }
    }
}
