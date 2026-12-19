import SwiftUI

struct PillPicker<Value: Hashable>: View {
    @Binding var selection: Value
    let options: [Value]
    let label: (Value) -> String

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: Grid.pt8) {
                    ForEach(options, id: \.self, content: chip)
                }
            }
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    @ContentBuilder
    private func chip(_ option: Value) -> some View {
        let isSelected = (option == selection)
        Button(label(option)) {
            selection = option
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(isSelected ? .black : .primary)
        .padding(.horizontal, Grid.pt16)
        .padding(.vertical, Grid.pt8)
        .background(Color.primary.opacity(isSelected ? 1 : 0.1), in: Capsule())
        .buttonStyle(.plain)
        .id(option)
    }
}

#Preview {
    @Previewable @State var motion = Picture.Motion.twinkle
    PillPicker(selection: $motion, options: Picture.Motion.allCases, label: \.rawValue)
        .padding(Grid.pt20)
        .background(.black)
        .preferredColorScheme(.dark)
}
