import SwiftUI

/// O símbolo do ícone: quatro anéis entrelaçados sobre uma cruz. Os anéis giram enquanto a resposta é preparada.
struct Emblem: View {
    var size: CGFloat
    var isActive = false

    var body: some View {
        ZStack {
            if isActive {
                TimelineView(.animation) { context in
                    let time = context.date.timeIntervalSinceReferenceDate
                    Rings(spread: 0.8 + 0.2 * cos(time * 4))
                        .stroke(lineWidth: line)
                        .rotationEffect(.degrees((time * 110).truncatingRemainder(dividingBy: 360)))
                }
            } else {
                Rings(spread: 1).stroke(lineWidth: line)
            }
            Cross().fill()
        }
        .foregroundStyle(.tint)
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var line: CGFloat { max(1.2, size * 0.045) }

    private nonisolated struct Rings: Shape {
        var spread: CGFloat

        func path(in rect: CGRect) -> Path {
            let radius = rect.width * 0.245
            let offset = rect.width * 0.235 * spread
            var path = Path()
            for (x, y) in [(0.0, -1.0), (1, 0), (0, 1), (-1, 0)] {
                let center = CGPoint(x: rect.midX + x * offset, y: rect.midY + y * offset)
                path.addEllipse(in: CGRect(
                    x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2
                ))
            }
            return path
        }
    }

    private nonisolated struct Cross: Shape {
        func path(in rect: CGRect) -> Path {
            let length = rect.width * 0.56, width = rect.width * 0.085
            var path = Path()
            path.addRoundedRect(
                in: CGRect(x: rect.midX - width / 2, y: rect.midY - length / 2, width: width, height: length),
                cornerSize: CGSize(width: width / 3, height: width / 3)
            )
            path.addRoundedRect(
                in: CGRect(x: rect.midX - length / 2, y: rect.midY - width / 2, width: length, height: width),
                cornerSize: CGSize(width: width / 3, height: width / 3)
            )
            return path
        }
    }
}

#Preview {
    VStack(spacing: 40) {
        Emblem(size: 120)
        Emblem(size: 24, isActive: true)
    }
}
