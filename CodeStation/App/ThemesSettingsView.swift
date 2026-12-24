import SwiftUI

struct ThemesSettingsView: View {
    private enum Constants {
        static let contentPadding: CGFloat = 24
        static let sectionSpacing: CGFloat = 14
        static let swatchSpacing: CGFloat = 10
        static let sliderWidth: CGFloat = 200
        static let optionSpacing: CGFloat = 6
        static let colorRowSpacing: CGFloat = 18
        static let recentSwatchSize: CGFloat = 20
        static let recentSwatchSpacing: CGFloat = 8
        static let rememberColorDelay: Duration = .milliseconds(800)
    }

    @Bindable var viewModel: AppViewModel
    @State private var colorToRemember: String?
    @State private var fontFamilies = TerminalFont.families(installed: TerminalFont.installedFamilies)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Constants.sectionSpacing) {
                Text(Strings.Themes.sectionTitle)
                    .font(.title2.weight(.semibold))

                swatchRow(title: Strings.Themes.lightSection, themes: AppTheme.light)
                swatchRow(title: Strings.Themes.darkSection, themes: AppTheme.dark)

                Divider()

                option(title: Strings.Themes.barStyleTitle) {
                    Picker(Strings.Themes.barStyleTitle, selection: barStyle) {
                        ForEach(BarStyle.allCases) { style in
                            Text(style.label).tag(style)
                        }
                    }
                }

                opacitySlider

                option(title: Strings.Themes.terminalBackgroundTitle) {
                    Picker(Strings.Themes.terminalBackgroundTitle, selection: terminalBackground) {
                        ForEach(TerminalBackgroundMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                }

                terminalColors

                if !viewModel.recentTerminalColors.isEmpty {
                    recentColors
                }

                terminalFont

                TerminalPreview(palette: viewModel.terminalPalette, fontFamily: viewModel.terminalFontFamily)
                    .accessibilityLabel(Strings.Themes.previewTitle)
            }
            .padding(Constants.contentPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        // A color well reports every step of a drag, so a color only counts
        // as used once the user has stopped on it.
        .task(id: colorToRemember) {
            guard let color = colorToRemember else { return }
            try? await Task.sleep(for: Constants.rememberColorDelay)
            guard !Task.isCancelled else { return }
            viewModel.rememberTerminalColor(color)
        }
    }

    private var terminalColors: some View {
        HStack(spacing: Constants.colorRowSpacing) {
            ColorPicker(Strings.Themes.terminalBackgroundColor, selection: backgroundColor, supportsOpacity: false)
            ColorPicker(Strings.Themes.terminalTextColor, selection: textColor, supportsOpacity: false)
            if viewModel.terminalTextColor != nil {
                Button(Strings.Themes.terminalTextAutomatic) {
                    viewModel.setTerminalTextColor(nil)
                }
            }
        }
        .fixedSize()
    }

    private var recentColors: some View {
        HStack(spacing: Constants.recentSwatchSpacing) {
            Text(Strings.Themes.recentColorsTitle)
            ForEach(viewModel.recentTerminalColors, id: \.self) { hex in
                Menu {
                    Button(Strings.Themes.useAsBackground) {
                        viewModel.setTerminalCustomBackground(hex)
                        viewModel.rememberTerminalColor(hex)
                    }
                    Button(Strings.Themes.useAsTextColor) {
                        viewModel.setTerminalTextColor(hex)
                        viewModel.rememberTerminalColor(hex)
                    }
                } label: {
                    Image(nsImage: AppColors.swatchImage(hex: hex, diameter: Constants.recentSwatchSize))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel(Strings.Themes.recentColorLabel(hex))
            }
        }
    }

    private var terminalFont: some View {
        Picker(Strings.Themes.terminalFontTitle, selection: fontFamily) {
            ForEach(TerminalFont.families(installed: fontFamilies + [fontFamily.wrappedValue]), id: \.self) { family in
                Text(family).tag(family)
            }
        }
        .fixedSize()
    }

    private var backgroundColor: Binding<Color> {
        Binding(
            get: { AppColors.color(hex: viewModel.terminalPalette.background) },
            set: { pickColor($0, current: viewModel.terminalPalette.background) { viewModel.setTerminalCustomBackground($0) } }
        )
    }

    private var textColor: Binding<Color> {
        Binding(
            get: { AppColors.color(hex: viewModel.terminalPalette.foreground) },
            set: { pickColor($0, current: viewModel.terminalPalette.foreground) { viewModel.setTerminalTextColor($0) } }
        )
    }

    // A color well also writes back the color it was given when it opens,
    // which must not count as the user picking a custom color.
    private func pickColor(_ color: Color, current: String, apply: (String) -> Void) {
        guard let hex = AppColors.hex(from: NSColor(color)), hex != AppColors.normalizedHex(current) else { return }
        apply(hex)
        colorToRemember = hex
    }

    private var fontFamily: Binding<String> {
        Binding(
            get: { viewModel.terminalFontFamily ?? TerminalFont.defaultFamily },
            set: { viewModel.setTerminalFontFamily($0) }
        )
    }

    private var barStyle: Binding<BarStyle> {
        Binding(get: { viewModel.barStyle }, set: { viewModel.setBarStyle($0) })
    }

    private var barOpacity: Binding<Double> {
        Binding(get: { viewModel.barOpacityPercent }, set: { viewModel.setBarOpacityPercent($0) })
    }

    private var opacitySlider: some View {
        HStack {
            Text(Strings.Themes.opacityTitle)
            Slider(value: barOpacity, in: BarStyle.opacityRange)
                .frame(width: Constants.sliderWidth)
                .accessibilityLabel(Strings.Themes.opacityTitle)
            Text(Strings.Themes.opacityValue(viewModel.barOpacityPercent))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
    }

    private var terminalBackground: Binding<TerminalBackgroundMode> {
        Binding(get: { viewModel.terminalBackgroundMode }, set: { viewModel.setTerminalBackgroundMode($0) })
    }

    private func swatchRow(title: String, themes: [AppTheme]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            HStack(spacing: Constants.swatchSpacing) {
                ForEach(themes) { theme in
                    ThemeSwatch(theme: theme, isSelected: viewModel.theme == theme) {
                        viewModel.setTheme(theme)
                    }
                }
            }
        }
    }

    private func option<Control: View>(title: String, @ViewBuilder control: () -> Control) -> some View {
        VStack(alignment: .leading, spacing: Constants.optionSpacing) {
            Text(title)
                .font(.headline)
            control()
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
        }
    }
}

/// A few sample lines drawn with the terminal's colors and font.
struct TerminalPreview: View {
    private enum Constants {
        static let fontSize: CGFloat = 12
        static let lineSpacing: CGFloat = 4
        static let padding: CGFloat = 12
        static let cornerRadius: CGFloat = 8
        static let borderOpacity: Double = 0.35
        static let blue = "blue"
        static let green = "green"
        static let red = "red"
    }

    private struct Segment {
        let text: String
        var color: Color?
    }

    let palette: TerminalPalette
    let fontFamily: String?

    private var lines: [[Segment]] {
        [
            [
                Segment(text: Strings.Themes.previewPath, color: ansi(Constants.blue)),
                Segment(text: Strings.Themes.previewPrompt + Strings.Themes.previewCommand),
            ],
            [Segment(text: Strings.Themes.previewOutput)],
            [Segment(text: Strings.Themes.previewPassed, color: ansi(Constants.green))],
            [Segment(text: Strings.Themes.previewFailed, color: ansi(Constants.red))],
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Constants.lineSpacing) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                if let cellWidthEm = TerminalFont.cellWidthEm(for: fontFamily) {
                    grid(line, cellWidth: cellWidthEm * Constants.fontSize)
                } else {
                    line.reduce(Text(verbatim: "")) { $0 + Text($1.text).foregroundColor($1.color) }
                }
            }
        }
        .font(.custom(fontFamily ?? TerminalFont.defaultFamily, size: Constants.fontSize))
        .foregroundStyle(AppColors.color(hex: palette.foreground))
        .padding(Constants.padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AppColors.color(hex: palette.background))
        .clipShape(RoundedRectangle(cornerRadius: Constants.cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Constants.cornerRadius)
                .strokeBorder(Color.gray.opacity(Constants.borderOpacity))
        }
        .accessibilityElement(children: .combine)
    }

    private func ansi(_ name: String) -> Color {
        AppColors.color(hex: palette.ansi[name] ?? palette.foreground)
    }

    /// One character per cell, the way the terminal lays out a font that is
    /// not fixed-width.
    private func grid(_ line: [Segment], cellWidth: CGFloat) -> some View {
        let cells = line.flatMap { segment in segment.text.map { (character: $0, color: segment.color) } }
        return HStack(spacing: 0) {
            ForEach(Array(cells.enumerated()), id: \.offset) { _, cell in
                Text(String(cell.character))
                    .foregroundColor(cell.color)
                    .fixedSize()
                    .frame(width: cellWidth, alignment: .leading)
            }
        }
    }
}

/// A small picture of the app in a theme's colors: sidebar, top bar, a
/// terminal header and its accent.
struct ThemeSwatch: View {
    private enum Constants {
        static let width: CGFloat = 76
        static let height: CGFloat = 50
        static let cornerRadius: CGFloat = 7
        static let sidebarWidth: CGFloat = 20
        static let barHeight: CGFloat = 9
        static let headerHeight: CGFloat = 8
        static let terminalInset: CGFloat = 5
        static let accentSize: CGFloat = 5
        static let selectedBorder: CGFloat = 2.5
        static let border: CGFloat = 1
        static let borderOpacity: Double = 0.35
        static let nameFontSize: CGFloat = 11
    }

    let theme: AppTheme
    let isSelected: Bool
    let onSelect: () -> Void

    var body: some View {
        Button(action: onSelect) {
            VStack(spacing: 5) {
                preview
                Text(theme.name)
                    .font(.system(size: Constants.nameFontSize, weight: isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(theme.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var preview: some View {
        HStack(spacing: 0) {
            AppColors.color(hex: theme.sidebar)
                .frame(width: Constants.sidebarWidth)
            VStack(spacing: 0) {
                AppColors.color(hex: theme.bar)
                    .frame(height: Constants.barHeight)
                VStack(spacing: 0) {
                    AppColors.color(hex: theme.header)
                        .frame(height: Constants.headerHeight)
                        .overlay(alignment: .leading) {
                            Circle()
                                .fill(AppColors.color(hex: theme.accent))
                                .frame(width: Constants.accentSize, height: Constants.accentSize)
                                .padding(.leading, 3)
                        }
                    AppColors.color(hex: theme.terminalBackground)
                }
                .clipShape(RoundedRectangle(cornerRadius: 2))
                .padding(Constants.terminalInset)
                .background(AppColors.color(hex: theme.window))
            }
        }
        .frame(width: Constants.width, height: Constants.height)
        .clipShape(RoundedRectangle(cornerRadius: Constants.cornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: Constants.cornerRadius)
                .strokeBorder(
                    isSelected ? AppColors.color(hex: theme.accent) : Color.gray.opacity(Constants.borderOpacity),
                    lineWidth: isSelected ? Constants.selectedBorder : Constants.border
                )
        }
    }
}
