import SwiftUI

struct EditorView: View {
    @Environment(\.dismiss) private var dismiss: DismissAction
    @Environment(Tree.self) private var tree: Tree
    @State private var form: FormState
    @State private var baseScene: LightScene?
    @State private var didDiscard = false
    @State private var sendFeedback = false
    @State private var isRenaming = false
    @State private var newName = ""
    @State private var newID = UUID().uuidString
    private let initialForm: FormState
    private let existing: Preset?
    private static let treeShare = 0.32

    init(preset: Preset? = nil) {
        let form = preset.map { FormState(preset: $0) } ?? FormState()
        _form = State(initialValue: form)
        _baseScene = State(initialValue: preset?.scene)
        self.initialForm = form
        self.existing = preset
    }

    var body: some View {
        let preset = currentPreset
        NavigationStack {
            editorBody(for: preset)
                .navigationTitle(form.name)
                .toolbar { toolbar(for: preset) }
                .onChange(of: form.style) { form.clampToStyle() }
                .alert("Rename", isPresented: $isRenaming) {
                    TextField("Name", text: $newName)
                    Button("Cancel", role: .cancel) {}
                    Button("Rename", action: rename)
                }
                .onDisappear(perform: finish)
        }
    }

    private func editorBody(for preset: Preset) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                TreeCanvas(
                    renderer: PresetRenderer(preset: preset),
                    bulbs: tree.library.bulbs
                )
                .containerRelativeFrame(.vertical) { height, _ in
                    height * Self.treeShare
                }
                VStack(alignment: .leading, spacing: Grid.pt24) {
                    controls
                }
                .padding(Grid.pt20)
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .all)
        .safeAreaBar(edge: .bottom) { sendButton(for: preset) }
        .background(.black)
        .toggleStyle(.switch)
        .tint(.primary)
        .navigationBarTitleDisplayMode(.inline)
    }

    @ToolbarContentBuilder
    private func toolbar(for preset: Preset) -> some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Close", systemImage: "xmark", role: .close) {
                dismiss()
            }
        }
        if isComposing {
            ToolbarItem(placement: .confirmationAction) {
                Button("Save", systemImage: "checkmark", role: .confirm, action: saveAndDismiss)
            }
        }
        ToolbarItemGroup(placement: .secondaryAction) {
            Button("Undo", systemImage: "arrow.uturn.backward", action: undo)
                .disabled(!canUndo)
            if let builtIn = resetTarget(for: preset) {
                Button("Reset to Default", systemImage: "arrow.counterclockwise") {
                    baseScene = builtIn
                    form = FormState(preset: .scene(builtIn))
                }
            }
            Button("Rename", systemImage: "pencil") {
                newName = form.name
                isRenaming = true
            }
            if let existing {
                existingActions(existing)
            }
        }
    }

    @ContentBuilder
    private func sendButton(for preset: Preset) -> some View {
        let isOnTree = tree.isShowing(preset)
        Button(action: sendToTree) {
            Group {
                if isOnTree {
                    Label("On Tree", systemImage: "checkmark")
                } else {
                    Text("Send to Tree")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glass)
        .controlSize(.large)
        .disabled(isOnTree)
        .padding(.horizontal, Grid.pt20)
        .padding(.bottom, Grid.pt8)
        .sensoryFeedback(.impact(weight: .light), trigger: sendFeedback)
    }

    // MARK: - Controls

    @ContentBuilder
    private var controls: some View {
        if isComposing {
            composerControls
        } else if let scene = baseScene {
            if let decoded = scene.decodedBytes {
                sceneControls(decoded)
            } else {
                fixedSceneControls
            }
        } else {
            pictureControls
        }
    }

    @ContentBuilder
    private var composerControls: some View {
        section("Style") {
            PillPicker(selection: $form.style, options: Style.all, label: \.title)
        }
        section((form.style == .solid) ? "Color" : "Colors") {
            PalettePicker(colors: $form.colors, maxCount: form.style.maxColors)
        }
        switch form.style {
        case .solid:
            EmptyView()
        case .effect(let effect):
            if let range = effect.directionRange {
                section(effect.directionTitle) {
                    PillPicker(selection: $form.direction, options: Array(range)) {
                        SceneBytes.directionLabel($0, effect: effect.effectID)
                    }
                }
            }
            SpeedSlider(speed: $form.speed)
            Toggle("Sparkle", isOn: $form.hasSparkle)
            if form.hasSparkle {
                ColorPicker("Sparkle Color", selection: sparkleColorBinding, supportsOpacity: false)
            }
        case .pattern:
            motionControls
        }
    }

    @ContentBuilder
    private var pictureControls: some View {
        section("Pattern") {
            PillPicker(
                selection: $form.pattern, options: Picture.Pattern.allCases, label: \.rawValue
            )
        }
        section("Colors") {
            PalettePicker(
                colors: $form.colors, maxCount: Picture.maxColors, defaultColors: defaultColors
            )
        }
        motionControls
    }

    private var fixedSceneControls: some View {
        section("Colors") {
            PalettePicker.swatch(form.colors)
            Text("Colors are fixed for this scene.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ContentBuilder
    private var motionControls: some View {
        section("Motion") {
            PillPicker(selection: $form.motion, options: Picture.Motion.allCases, label: \.rawValue)
        }
        if form.motion != .still {
            SpeedSlider(speed: $form.speed)
        }
    }

    @ContentBuilder
    private func existingActions(_ existing: Preset) -> some View {
        let isFavorite = tree.library.isFavorite(existing)
        Button(
            isFavorite ? "Unfavourite" : "Favourite",
            systemImage: isFavorite ? "star.slash" : "star"
        ) {
            tree.library.toggleFavorite(existing)
        }
        if existing.isEditable {
            Button("Duplicate", systemImage: "plus.square.on.square", action: duplicate)
        }
        Button("Delete", systemImage: "trash", role: .destructive, action: delete)
    }

    @ContentBuilder
    private func sceneControls(_ decoded: SceneBytes) -> some View {
        section("Colors") {
            PalettePicker(
                colors: $form.colors,
                maxCount: decoded.colors.count,
                isResizable: false,
                defaultColors: defaultColors
            )
        }
        if let range = decoded.directionRange {
            section(decoded.directionTitle) {
                PillPicker(
                    selection: $form.direction, options: Array(range), label: decoded.directionLabel
                )
            }
        }
        if decoded.speed != nil {
            SpeedSlider(speed: $form.speed)
        }
    }

    private func section<Content: View>(
        _ title: String, @ContentBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Grid.pt8) {
            Text(title)
            content()
        }
    }

    // MARK: - Actions

    private var isComposing: Bool {
        existing == nil
    }

    private var canUndo: Bool {
        (form != initialForm) || (baseScene != existing?.scene)
    }

    private var currentPreset: Preset {
        form.makePreset(id: existing?.id ?? newID, isComposing: isComposing, baseScene: baseScene)
    }

    private var sparkleColorBinding: Binding<Color> {
        Binding {
            form.sparkleColor.color
        } set: {
            form.sparkleColor = RGB($0)
        }
    }

    private var defaultColors: [RGB]? {
        switch existing {
        case .scene(let scene):
            let baseline = tree.library.builtIn(scene)?.param ?? scene.param
            return SceneBytes(type: scene.type, base64: baseline)?.colors
        case .picture(let picture):
            return picture.colors
        case nil:
            return nil
        }
    }

    private func resetTarget(for preset: Preset) -> LightScene? {
        guard case .scene(let scene) = preset else { return nil }
        guard let builtIn = tree.library.builtIn(scene), builtIn != scene else { return nil }
        return builtIn
    }

    private func undo() {
        form = initialForm
        baseScene = existing?.scene
    }

    private func rename() {
        let trimmed = newName.trimmingCharacters(in: .whitespaces)
        if !trimmed.isEmpty { form.name = trimmed }
    }

    private func delete() {
        guard let existing else { return }
        didDiscard = true
        tree.library.delete(existing)
        dismiss()
    }

    private func duplicate() {
        let copy = tree.library.duplicate(currentPreset)
        tree.library.save(copy)
        tree.play(copy)
        didDiscard = true
        dismiss()
    }

    private func saveAndDismiss() {
        saveChanges()
        tree.play(currentPreset)
        dismiss()
    }

    private func sendToTree() {
        if isComposing {
            tree.preview(currentPreset)
        } else {
            saveChanges()
            tree.play(currentPreset)
        }
        sendFeedback.toggle()
    }

    private func finish() {
        if !isComposing, !didDiscard { saveChanges() }
        tree.previewing = nil
    }

    private func saveChanges() {
        if form.name.trimmingCharacters(in: .whitespaces).isEmpty {
            form.name = initialForm.name
        }
        let next = currentPreset
        if isComposing || (tree.library.preset(id: next.id) != next) {
            tree.library.save(next)
        }
    }
}

// MARK: - Form

private struct FormState: Equatable {
    var name = "New Scene"
    var style = Style.effect(.chase)
    var colors: [RGB] = [.red, .white]
    var speed = 90
    var direction = 5
    var pattern = Picture.Pattern.mix
    var motion = Picture.Motion.twinkle
    var hasSparkle = false
    var sparkleColor = RGB.white

    init() {}

    init(preset: Preset) {
        switch preset {
        case .picture(let picture):
            self.name = picture.name
            self.colors = picture.colors
            self.speed = picture.speed
            self.pattern = picture.pattern
            self.motion = picture.motion
        case .scene(let scene):
            let decoded = scene.decodedBytes
            self.name = scene.name
            self.colors = scene.colors
            self.speed = decoded?.speed ?? 50
            self.direction = decoded?.direction ?? 1
        }
    }

    mutating func clampToStyle() {
        colors = Array(colors.prefix(style.maxColors))
        if case .effect(let effect) = style, let range = effect.directionRange {
            direction = min(range.upperBound, max(range.lowerBound, direction))
        }
    }

    func makePreset(id: String, isComposing: Bool, baseScene: LightScene?) -> Preset {
        if isComposing {
            switch style {
            case .effect(let effect):
                let draft = SceneDraft(
                    name: name,
                    effect: effect,
                    colors: colors,
                    speed: speed,
                    direction: direction,
                    hasSparkle: hasSparkle,
                    sparkleColor: sparkleColor
                )
                return .scene(draft.makeScene(id: id))
            case .pattern(let pattern):
                let picture = Picture(
                    id: id,
                    name: name,
                    colors: colors,
                    pattern: pattern,
                    motion: motion,
                    speed: speed
                )
                return .picture(picture)
            case .solid:
                return .picture(Picture(id: id, name: name, colors: Array(colors.prefix(1))))
            }
        }
        if var scene = baseScene {
            scene.name = name
            if let decoded = scene.decodedBytes {
                var next = decoded
                if colors != decoded.colors { next = next.applyingPalette(colors) }
                if decoded.speed != nil, speed != decoded.speed { next = next.withSpeed(speed) }
                if decoded.direction != nil, direction != decoded.direction {
                    next = next.withDirection(direction)
                }
                scene.param = next.base64
            }
            return .scene(scene)
        }
        let picture = Picture(
            id: id, name: name, colors: colors, pattern: pattern, motion: motion, speed: speed
        )
        return .picture(picture)
    }
}

private enum Style: Hashable {
    case solid
    case effect(SceneDraft.Effect)
    case pattern(Picture.Pattern)

    static let all: [Style] =
        [.solid] + SceneDraft.Effect.allCases.map(Style.effect)
        + Picture.Pattern.allCases.map(Style.pattern)

    var title: String {
        switch self {
        case .solid: "Solid"
        case .effect(let effect): effect.rawValue
        case .pattern(let pattern): "Tree \(pattern.rawValue)"
        }
    }

    var maxColors: Int {
        switch self {
        case .solid: 1
        case .effect: SceneDraft.maxColors
        case .pattern: Picture.maxColors
        }
    }
}

private struct SpeedSlider: View {
    @Binding var speed: Int

    var body: some View {
        let snapped = max(10, min(100, Int((Double(speed) / 10).rounded()) * 10))
        let binding = Binding(get: { Double(snapped) }, set: { speed = Int($0.rounded()) })
        VStack(alignment: .leading, spacing: Grid.pt4) {
            LabeledContent("Speed", value: "\(snapped)%")
                .monospacedDigit()
            Slider(value: binding, in: 10...100, step: 10)
        }
    }
}

#Preview {
    EditorView(preset: .picture(.preview))
        .environment(Tree.preview)
        .preferredColorScheme(.dark)
}
