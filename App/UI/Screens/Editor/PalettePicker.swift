import SwiftUI

struct PalettePicker: View {
    @State private var isCustomizing = false
    @Binding var colors: [RGB]
    let maxCount: Int
    var isResizable = true
    var defaultColors: [RGB]? = nil
    private static let swatchWidth = Grid.pt56 + Grid.pt16
    private static let swatchHeight = Grid.pt32 + Grid.pt4
    private static let customID = "custom"

    var body: some View {
        let showsCustom = isCustomizing || (selected == nil)
        VStack(alignment: .leading, spacing: Grid.pt16) {
            choices(showsCustom: showsCustom)
            if showsCustom {
                customColors
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
        .animation(.snappy, value: showsCustom)
        .sensoryFeedback(.selection, trigger: selected?.id)
    }

    private var customColors: some View {
        HStack(spacing: Grid.pt8) {
            ForEach(colors.indices, id: \.self) { index in
                ColorPicker(
                    "Color \(index + 1)",
                    selection: colorBinding(at: index),
                    supportsOpacity: false
                )
                .labelsHidden()
                .frame(width: Self.swatchHeight, height: Self.swatchHeight)
            }
            if isResizable, maxCount > 1 {
                countButtons
            }
            Spacer(minLength: 0)
        }
    }

    private var countButtons: some View {
        HStack(spacing: Grid.pt8) {
            Button("Remove Color", systemImage: "minus") {
                colors.removeLast()
            }
            .disabled(colors.count <= 1)
            Button("Add Color", systemImage: "plus") {
                colors.append(colors.last ?? .white)
            }
            .disabled(colors.count >= maxCount)
        }
        .labelStyle(.iconOnly)
        .font(.subheadline.weight(.semibold))
        .frame(height: Self.swatchHeight)
        .buttonStyle(.bordered)
        .buttonBorderShape(.circle)
    }

    private func choices(showsCustom: Bool) -> some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: Grid.pt8) {
                    ForEach(palettes, content: paletteButton)
                    customButton(isSelected: showsCustom)
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onAppear { proxy.scrollTo(selected?.id ?? Self.customID, anchor: .center) }
        }
    }

    private func customButton(isSelected: Bool) -> some View {
        Button {
            isCustomizing = true
        } label: {
            choice("Custom", isSelected: isSelected) {
                if selected == nil {
                    Self.stripes(colors)
                } else {
                    Capsule()
                        .fill(Color.primary.opacity(0.1))
                        .overlay {
                            Image(systemName: "plus")
                                .font(.subheadline.weight(.semibold))
                        }
                }
            }
        }
        .buttonStyle(.plain)
        .id(Self.customID)
    }

    @ContentBuilder
    private func paletteButton(_ palette: Palette) -> some View {
        let isSelected = !isCustomizing && (selected == palette)
        Button {
            isCustomizing = false
            colors = palette.colors
        } label: {
            choice(palette.name, isSelected: isSelected) {
                Self.stripes(palette.colors)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .id(palette.id)
    }

    private func choice<Swatch: View>(
        _ name: String, isSelected: Bool, @ContentBuilder swatch: () -> Swatch
    ) -> some View {
        swatch()
            .frame(width: Self.swatchWidth, height: Self.swatchHeight)
            .clipShape(Capsule())
            .overlay {
                if isSelected {
                    Capsule()
                        .strokeBorder(.black, lineWidth: 4)
                    Capsule()
                        .strokeBorder(Color.primary, lineWidth: 2)
                }
            }
            .contentShape(Capsule())
            .accessibilityLabel(name)
    }

    static func swatch(_ colors: [RGB]) -> some View {
        stripes(colors)
            .frame(width: swatchWidth, height: swatchHeight)
            .clipShape(Capsule())
    }

    private static func stripes(_ colors: [RGB]) -> some View {
        HStack(spacing: 0) {
            ForEach(colors.indices, id: \.self) { index in
                Rectangle()
                    .fill(colors[index].color)
            }
        }
    }

    private var palettes: [Palette] {
        let range = (isResizable ? 1 : maxCount)...maxCount
        var list = Palette.choices(count: range)
        guard let defaultColors, range.contains(defaultColors.count) else { return list }
        if let index = list.firstIndex(where: { $0.colors == defaultColors }) {
            list.insert(list.remove(at: index), at: 0)
        } else {
            list.insert(Palette(default: defaultColors), at: 0)
        }
        return list
    }

    private var selected: Palette? {
        palettes.first { $0.colors == colors }
    }

    private func colorBinding(at index: Int) -> Binding<Color> {
        Binding {
            colors.indices.contains(index) ? colors[index].color : .clear
        } set: {
            if colors.indices.contains(index) { colors[index] = RGB($0) }
        }
    }
}

#Preview {
    @Previewable @State var colors = Palette.all[2].colors
    PalettePicker(colors: $colors, maxCount: Picture.maxColors)
        .padding(Grid.pt20)
        .background(.black)
        .preferredColorScheme(.dark)
}
