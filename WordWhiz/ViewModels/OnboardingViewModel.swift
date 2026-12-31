import SwiftUI

@Observable
@MainActor
final class OnboardingViewModel {
    enum Step {
        case welcome
        case defaultPrompts
        case apiConfig
    }

    var currentStep: Int = 0
    private(set) var steps: [Step] = [.welcome, .apiConfig]

    var selectedPromptNames: Set<String> = []
    var onCompletePromptSelection: ((Set<String>) -> Void)?

    var totalSteps: Int { steps.count }

    var currentStepKind: Step {
        steps[min(max(currentStep, 0), steps.count - 1)]
    }

    var selectedDefaultPromptCount: Int {
        selectedPromptNames.count
    }

    func configure(includeDefaultPromptsStep: Bool) {
        currentStep = 0
        if includeDefaultPromptsStep {
            steps = [.welcome, .defaultPrompts, .apiConfig]
            selectedPromptNames = Set(Constants.defaultPrompts.map(\.name))
        } else {
            steps = [.welcome, .apiConfig]
            selectedPromptNames = []
        }
    }

    func toggleDefaultPrompt(named name: String) {
        if selectedPromptNames.contains(name) {
            selectedPromptNames.remove(name)
        } else {
            selectedPromptNames.insert(name)
        }
    }

    func nextStep() {
        if currentStep < totalSteps - 1 {
            currentStep += 1
        }
    }

    func previousStep() {
        if currentStep > 0 {
            currentStep -= 1
        }
    }

    func completeOnboarding() {
        if steps.contains(.defaultPrompts) {
            onCompletePromptSelection?(selectedPromptNames)
        }
        UserDefaults.standard.set(true, forKey: Constants.hasCompletedOnboardingKey)
        // Close the onboarding window
        NSApp.windows.first { $0.title.contains("Onboarding") || $0.identifier?.rawValue == "onboarding" }?.close()
    }
}
