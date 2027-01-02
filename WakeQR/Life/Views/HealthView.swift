import SwiftUI

/// The health tab is fitness only: the week's morning and evening plan. Nutrition and progress were
/// removed (the daily weight now lives in «يومي», in the food and gym block).
struct HealthView: View {
    var body: some View { FitnessView() }
}
