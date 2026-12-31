import SwiftUI

struct DefaultPromptsStepView: View {
    @Environment(OnboardingViewModel.self) var onboardingVM

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 6) {
                Text("选择默认指令")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(BrandColors.textPrimary)

                Text("检测到本地还没有指令。请勾选需要新增到本地的内置指令（已选 \(onboardingVM.selectedDefaultPromptCount)/\(Constants.defaultPrompts.count) 条），之后可在「设置 → 指令管理」中随时修改。")
                    .font(.system(size: 13))
                    .foregroundColor(BrandColors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 14)

            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(Constants.defaultPrompts.enumerated()), id: \.element.name) { _, item in
                        promptRow(for: item)
                    }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 16)
            }
        }
    }

    @ViewBuilder
    private func promptRow(for item: (name: String, template: String, sortOrder: Int)) -> some View {
        let isSelected = onboardingVM.selectedPromptNames.contains(item.name)

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Button {
                    onboardingVM.toggleDefaultPrompt(named: item.name)
                } label: {
                    Image(systemName: isSelected ? "checkmark.square.fill" : "square")
                        .font(.system(size: 16))
                        .foregroundColor(isSelected ? BrandColors.accent : BrandColors.textMuted)
                }
                .buttonStyle(.plain)

                Text(item.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(BrandColors.textPrimary)

                Spacer()

                Text(isSelected ? "将新增" : "不新增")
                    .font(.system(size: 11))
                    .foregroundColor(isSelected ? BrandColors.accent : BrandColors.textMuted)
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
                .stroke(isSelected ? BrandColors.accent.opacity(0.6) : BrandColors.border, lineWidth: 1)
        )
    }
}
