import SwiftUI

struct PresetRow: View {
    @Environment(Tree.self) private var tree: Tree
    @Binding var editing: Preset?
    let preset: Preset
    let isPlaying: Bool
    private static let titleSize: Double = 26

    var body: some View {
        rowContent
            .onTapGesture { tree.play(preset) }
            .onLongPressGesture(perform: edit)
            .sensoryFeedback(.impact, trigger: (editing?.id == preset.id)) { _, active in active }
            .sensoryFeedback(.selection, trigger: isPlaying) { _, playing in playing }
            .animation(.easeOut(duration: 0.2), value: isPlaying)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(preset.name)
            .accessibilityAddTraits(isPlaying ? [.isButton, .isSelected] : .isButton)
            .swipeActions(edge: .leading) { favoriteButton }
            .swipeActions { deleteButton }
            .id(preset.id)
    }

    private var rowContent: some View {
        VStack(alignment: .leading, spacing: Grid.pt8) {
            header
            BulbStrip(renderer: PresetRenderer(preset: preset), isPlaying: isPlaying)
        }
        .padding(Grid.pt8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
    }

    private var header: some View {
        HStack(spacing: Grid.pt8) {
            if isPlaying {
                Image(systemName: "play.fill")
                    .font(.subheadline)
            }
            Text(preset.name)
                .font(.system(size: Self.titleSize, weight: .semibold))
                .foregroundStyle(Color.primary.opacity(isPlaying ? 1 : 0.85))
            if let origin = tree.library.origin(of: preset), origin != .original {
                Text(origin.rawValue)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Color.primary.opacity(0.75))
                    .padding(.horizontal, Grid.pt8)
                    .padding(.vertical, Grid.pt4)
                    .background(Color.primary.opacity(0.14), in: Capsule())
            }
        }
    }

    @ContentBuilder
    private var favoriteButton: some View {
        let isFavorite = tree.library.isFavorite(preset)
        Button(
            isFavorite ? "Unfavourite" : "Favourite",
            systemImage: isFavorite ? "star.slash" : "star"
        ) {
            tree.library.toggleFavorite(preset)
        }
        .tint(.yellow)
    }

    private var deleteButton: some View {
        Button("Delete", systemImage: "trash", role: .destructive) {
            tree.library.delete(preset)
        }
    }

    private func edit() {
        editing = preset
    }
}

private struct BulbStrip: View {
    @State private var isVisible = false
    let renderer: PresetRenderer
    let isPlaying: Bool
    private static let bulbCount = 12

    var body: some View {
        TimelineView(.animation(paused: !isVisible || !renderer.isAnimated)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: Grid.pt8) {
                ForEach(0..<Self.bulbCount, id: \.self) { index in
                    let color = renderer.color(at: index, total: Self.bulbCount, time: time)
                    Circle()
                        .fill(color)
                        .frame(width: Grid.pt8, height: Grid.pt8)
                        .shadow(color: color, radius: isPlaying ? Grid.pt4 : 1)
                }
            }
        }
        .onScrollVisibilityChange(threshold: 0.01) { isVisible = $0 }
    }
}

#Preview {
    VStack(spacing: Grid.pt12) {
        PresetRow(editing: .constant(nil), preset: .scene(.preview), isPlaying: true)
        PresetRow(editing: .constant(nil), preset: .picture(.preview), isPlaying: false)
    }
    .environment(Tree.preview)
    .padding(Grid.pt16)
    .background(.black)
    .preferredColorScheme(.dark)
}
