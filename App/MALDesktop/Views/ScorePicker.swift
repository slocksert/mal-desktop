import SwiftUI

struct ScorePicker: View {
    let score: Int
    let onPick: (Int) -> Void

    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...10, id: \.self) { value in
                Button { onPick(value == score ? 0 : value) } label: {
                    Text(verbatim: "\(value)")
                        .font(.system(size: 10, weight: .semibold))
                        .frame(maxWidth: .infinity, minHeight: 24)
                        .foregroundStyle(value <= score ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
                        .background(value <= score ? AnyShapeStyle(.tint) : AnyShapeStyle(.fill.tertiary),
                                    in: .rect(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
