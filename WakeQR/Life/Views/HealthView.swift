import SwiftUI

/// Fitness, nutrition and progress share one tab, switched from the top.
struct HealthView: View {
    enum Part: Int, CaseIterable { case fitness, nutrition, progress
        var label: String { ["اللياقة", "التغذية", "التقدّم"][rawValue] }
    }
    // A launch argument (-healthSection N) opens a given section; used by the CI screenshots.
    @State private var section = Part(rawValue: UserDefaults.standard.integer(forKey: "healthSection")) ?? .fitness

    var body: some View {
        Group {
            switch section {
            case .fitness: FitnessView()
            case .nutrition: NutritionView()
            case .progress: ProgressTabView()
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            Picker("القسم", selection: $section) {
                ForEach(Part.allCases, id: \.self) { s in Text(s.label).tag(s) }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 4)
            .background(Theme.bg)
        }
    }
}
