import Charts
import SwiftUI

struct AnalystRatingChartView: View {
    let history: AnalystRatingHistory
    @State private var selectedDate: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Analyst Rating Changes")
                    .font(.headline)
                Text("\(history.symbol) · Most recent \(history.changes.count) actions")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart(history.changes) { change in
                PointMark(
                    x: .value("Date", change.date),
                    y: .value("Action", change.actionLabel)
                )
                .foregroundStyle(by: .value("Action", change.actionLabel))
                .symbolSize(75)

                if selectedChange?.id == change.id {
                    RuleMark(x: .value("Selected date", change.date))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartForegroundStyleScale([
                "Upgrade": .green,
                "Downgrade": .red,
                "Initiated": .blue,
                "Reiterated": .orange,
                "Maintained": .gray
            ])
            .chartXAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) {
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel(format: .dateTime.month(.abbreviated).year())
                }
            }
            .chartLegend(position: .bottom, alignment: .leading)
            .frame(height: 240)
            .accessibilityLabel(
                "\(history.symbol) analyst upgrade and downgrade history"
            )
            .accessibilityValue(accessibilitySummary)

            if let displayedChange {
                HStack(alignment: .firstTextBaseline) {
                    Text(displayedChange.actionLabel)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(color(for: displayedChange.action))

                    Text("\(displayedChange.firm): \(displayedChange.fromGrade) → \(displayedChange.toGrade)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text(displayedChange.date, format: .dateTime.month().day().year())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 8)
    }

    private var selectedChange: AnalystRatingChange? {
        guard let selectedDate else { return nil }

        return history.changes.min {
            abs($0.date.timeIntervalSince(selectedDate))
                < abs($1.date.timeIntervalSince(selectedDate))
        }
    }

    private var displayedChange: AnalystRatingChange? {
        selectedChange ?? history.changes.last
    }

    private var accessibilitySummary: String {
        guard let latest = history.changes.last else {
            return String(localized: "No analyst rating changes")
        }

        return String(
            localized: "\(history.changes.count) rating changes. Latest: \(latest.firm), \(latest.fromGrade) to \(latest.toGrade), \(latest.actionLabel)"
        )
    }

    private func color(for action: String) -> Color {
        switch action.lowercased() {
        case "up":
            .green
        case "down":
            .red
        case "init":
            .blue
        case "reit":
            .orange
        default:
            .secondary
        }
    }
}

#Preview {
    AnalystRatingChartView(
        history: AnalystRatingHistory(
            symbol: "AAPL",
            changes: [
                AnalystRatingChange(
                    date: .now.addingTimeInterval(-8_000_000),
                    firm: "Example Research",
                    fromGrade: "Hold",
                    toGrade: "Buy",
                    action: "up"
                ),
                AnalystRatingChange(
                    date: .now.addingTimeInterval(-4_000_000),
                    firm: "Market Analytics",
                    fromGrade: "Buy",
                    toGrade: "Hold",
                    action: "down"
                ),
                AnalystRatingChange(
                    date: .now,
                    firm: "Investment Group",
                    fromGrade: "",
                    toGrade: "Outperform",
                    action: "init"
                )
            ]
        )
    )
    .padding()
}
