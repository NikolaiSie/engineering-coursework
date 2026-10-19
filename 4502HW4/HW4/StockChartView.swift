import Charts
import SwiftUI

struct StockChartView: View {
    let history: StockHistory
    @State private var selectedDate: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(history.companyName)
                        .font(.headline)
                    Text("\(history.symbol) · Past year")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    if let latestPrice = history.latestPrice {
                        Text(
                            latestPrice,
                            format: .currency(code: history.currency)
                        )
                        .font(.headline)
                    }

                    if let percentageChange = history.percentageChange {
                        Text(
                            percentageChange / 100,
                            format: .percent.precision(.fractionLength(1))
                        )
                        .font(.caption)
                        .foregroundStyle(percentageChange >= 0 ? .green : .red)
                    }
                }
            }

            Chart {
                ForEach(history.prices) { price in
                    LineMark(
                        x: .value("Date", price.date),
                        y: .value("Closing Price", price.close)
                    )
                    .interpolationMethod(.catmullRom)
                    .foregroundStyle(.blue)
                }

                if let selectedPrice {
                    RuleMark(x: .value("Selected date", selectedPrice.date))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))

                    PointMark(
                        x: .value("Selected date", selectedPrice.date),
                        y: .value("Selected price", selectedPrice.close)
                    )
                    .foregroundStyle(.blue)
                }
            }
            .chartXSelection(value: $selectedDate)
            .chartYScale(domain: priceDomain)
            .chartXAxis {
                AxisMarks(values: .stride(by: .month, count: 3)) {
                    AxisGridLine()
                    AxisTick()
                    AxisValueLabel(format: .dateTime.month(.abbreviated))
                }
            }
            .chartYAxis {
                AxisMarks(
                    format: Decimal.FormatStyle.Currency(code: history.currency),
                    values: .automatic(desiredCount: 4)
                )
            }
            .frame(height: 220)
            .accessibilityLabel("\(history.symbol) closing prices over the past year")
            .accessibilityValue(accessibilitySummary)

            if let selectedPrice {
                HStack {
                    Text(selectedPrice.date, format: .dateTime.month().day().year())
                    Spacer()
                    Text(
                        selectedPrice.close,
                        format: .currency(code: history.currency)
                    )
                    .fontWeight(.semibold)
                }
                .font(.caption)
            }
        }
        .padding(.vertical, 8)
    }

    private var selectedPrice: StockPrice? {
        guard let selectedDate else { return nil }

        return history.prices.min {
            abs($0.date.timeIntervalSince(selectedDate))
                < abs($1.date.timeIntervalSince(selectedDate))
        }
    }

    private var accessibilitySummary: String {
        guard let latestPrice = history.latestPrice,
              let percentageChange = history.percentageChange else {
            return String(localized: "Price data unavailable")
        }

        let price = latestPrice.formatted(.currency(code: history.currency))
        let change = (percentageChange / 100).formatted(
            .percent.precision(.fractionLength(1))
        )
        return String(localized: "Latest price \(price), one-year change \(change)")
    }

    private var priceDomain: ClosedRange<Double> {
        let prices = history.prices.map(\.close)
        guard let minimum = prices.min(),
              let maximum = prices.max() else {
            return 0...1
        }

        let spread = maximum - minimum
        let padding = spread > 0
            ? spread * 0.08
            : max(maximum * 0.05, 1)

        return max(0, minimum - padding)...(maximum + padding)
    }
}

#Preview {
    StockChartView(
        history: StockHistory(
            symbol: "AAPL",
            companyName: "Apple Inc.",
            currency: "USD",
            prices: [
                StockPrice(date: .now.addingTimeInterval(-31_536_000), close: 175),
                StockPrice(date: .now.addingTimeInterval(-15_768_000), close: 205),
                StockPrice(date: .now, close: 230)
            ]
        )
    )
    .padding()
}
