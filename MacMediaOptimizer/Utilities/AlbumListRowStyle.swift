import SwiftUI

extension View {
    /// Applies a Liquid Glass surface (macOS 26+) with a material fallback on earlier systems.
    @ViewBuilder
    func liquidGlassCard(cornerRadius: CGFloat = 16, interactive: Bool = false) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if #available(macOS 26.0, *) {
            glassEffect(interactive ? .regular.interactive() : .regular, in: shape)
        } else {
            background(shape.fill(.regularMaterial))
                .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 1))
                .clipShape(shape)
        }
    }
}

extension View {
    /// A rounded "pill" action button matching the app's Liquid Glass look.
    @ViewBuilder
    func pillActionButton(prominent: Bool = false) -> some View {
        if #available(macOS 26.0, *) {
            if prominent {
                buttonStyle(.glassProminent)
                    .controlSize(.large)
                    .buttonBorderShape(.capsule)
            } else {
                buttonStyle(.glass)
                    .controlSize(.large)
                    .buttonBorderShape(.capsule)
            }
        } else {
            if prominent {
                buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .buttonBorderShape(.capsule)
            } else {
                buttonStyle(.bordered)
                    .controlSize(.large)
                    .buttonBorderShape(.capsule)
            }
        }
    }
}

/// A content card rendered with a Liquid Glass surface, matching the app's glass look.
struct GlassCard<Content: View>: View {
    var title: String?
    var cornerRadius: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                Text(title)
                    .font(.headline)
            }
            content()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(16)
        .liquidGlassCard(cornerRadius: cornerRadius)
    }
}
