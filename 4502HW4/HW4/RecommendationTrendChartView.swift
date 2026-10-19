import Charts
import SwiftUI

struct RecommendationTrendChartView: View {
    let trend: RecommendationTrend
    @State private var selectedPeriod: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Analyst Recommendation Trend")
                    .font(.headline)
                Text("\(trend.symbol) · Current month and previous three months")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Chart(trend.periods) { period in
                BarMark(
                    x: .value("Period", period.displayPeriod),
                    y: .value("Analysts", period.strongBuy)
                )
                .foregroundStyle(by: .value("Rating", "Strong Buy"))

                BarMark(
                    x: .value("Period", period.displayPeriod),
                    y: .value("Analysts", period.buy)
                )
                .foregroundStyle(by: .value("Rating", "Buy"))

                BarMark(
                    x: .value("Period", period.displayPeriod),
                    y: .value("Analysts", period.hold)
                )
                .foregroundStyle(by: .value("Rating", "Hold"))

                BarMark(
                    x: .value("Period", period.displayPeriod),
                    y: .value("Analysts", period.sell)
                )
                .foregroundStyle(by: .value("Rating", "Sell"))

                BarMark(
                    x: .value("Period", period.displayPeriod),
                    y: .value("Analysts", period.strongSell)
                )
                .foregroundStyle(by: .value("Rating", "Strong Sell"))

                if selectedPeriod == period.displayPeriod {
                    RuleMark(x: .value("Selected period", period.displayPeriod))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
                }
            }
            .chartXSelection(value: $selectedPeriod)
            .chartForegroundStyleScale([
                "Strong Buy": .green,
                "Buy": .mint,
                "Hold": .gray,
                "Sell": .orange,
                "Strong Sell": .red
            ])
            .chartYAxis {
                AxisMarks(values: .automatic(desiredCount: 5)) {
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel()
                }
            }
            .chartLegend(position: .bottom, alignment: .leading)
            .frame(height: 260)
            .accessibilityLabel(
                "\(trend.symbol) analyst recommendation trend over four months"
            )
            .accessibilityValue(accessibilitySummary)

            if let displayedPeriod {
                RecommendationSummaryRow(period: displayedPeriod)
            }
        }
        .padding(.vertical, 8)
    }

    private var accessibilitySummary: String {
        guard let current = trend.periods.last else {
            return String(localized: "No recommendation data")
        }

        return String(
            localized: "Current recommendations: \(current.strongBuy) strong buy, \(current.buy) buy, \(current.hold) hold, \(current.sell) sell, and \(current.strongSell) strong sell"
        )
    }

    private var displayedPeriod: RecommendationTrendPeriod? {
        guard let selectedPeriod else {
            return trend.periods.last
        }

        return trend.periods.first { $0.displayPeriod == selectedPeriod }
            ?? trend.periods.last
    }
}

private struct RecommendationSummaryRow: View {
    let period: RecommendationTrendPeriod

    var body: some View {
        Text(period.displayPeriod)
            .font(.subheadline.weight(.semibold))

        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 90), alignment: .leading)],
            alignment: .leading,
            spacing: 8
        ) {
            recommendationLabel("Strong Buy", count: period.strongBuy, color: .green)
            recommendationLabel("Buy", count: period.buy, color: .mint)
            recommendationLabel("Hold", count: period.hold, color: .gray)
            recommendationLabel("Sell", count: period.sell, color: .orange)
            recommendationLabel("Strong Sell", count: period.strongSell, color: .red)
        }
        .font(.caption)
    }

    private func recommendationLabel(
        _ title: LocalizedStringKey,
        count: Int,
        color: Color
    ) -> some View {
        HStack(spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 7, height: 7)
            Text(title)
            Text(count, format: .number)
                .fontWeight(.semibold)
        }
    }
}

#Preview {
    RecommendationTrendChartView(
        trend: RecommendationTrend(
            symbol: "AAPL",
            periods: [
                RecommendationTrendPeriod(
                    period: "-3m",
                    strongBuy: 5,
                    buy: 14,
                    hold: 9,
                    sell: 2,
                    strongSell: 1
                ),
                RecommendationTrendPeriod(
                    period: "-2m",
                    strongBuy: 6,
                    buy: 15,
                    hold: 8,
                    sell: 2,
                    strongSell: 1
                ),
                RecommendationTrendPeriod(
                    period: "-1m",
                    strongBuy: 7,
                    buy: 16,
                    hold: 8,
                    sell: 1,
                    strongSell: 1
                ),
                RecommendationTrendPeriod(
                    period: "0m",
                    strongBuy: 8,
                    buy: 17,
                    hold: 7,
                    sell: 1,
                    strongSell: 1
                )
            ]
        )
    )
    .padding()
}
