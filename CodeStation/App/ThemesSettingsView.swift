import SwiftUI

struct ThemesSettingsView: View {
    private enum Constants {
        static let contentPadding: CGFloat = 24
        static let sectionSpacing: CGFloat = 18
        static let swatchSpacing: CGFloat = 10
        static let pickerWidth: CGFloat = 280
    }

    @Bindable var viewModel: AppViewModel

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

                if viewModel.barStyle == .liquidGlass {
                    glassOpacitySlider
                }

                option(title: Strings.Themes.terminalBackgroundTitle) {
                    Picker(Strings.Themes.terminalBackgroundTitle, selection: terminalBackground) {
                        ForEach(TerminalBackgroundMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                }
            }
            .padding(Constants.contentPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var barStyle: Binding<BarStyle> {
        Binding(get: { viewModel.barStyle }, set: { viewModel.setBarStyle($0) })
    }

    private var glassOpacity: Binding<Double> {
        Binding(get: { viewModel.glassOpacity }, set: { viewModel.setGlassOpacity($0) })
    }

    private var glassOpacitySlider: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(Strings.Themes.glassOpacityTitle)
                .font(.headline)
            HStack {
                Slider(value: glassOpacity, in: BarStyle.glassOpacityRange)
                    .frame(width: Constants.pickerWidth)
                    .accessibilityLabel(Strings.Themes.glassOpacityTitle)
                Text(Strings.Themes.glassOpacityValue(viewModel.glassOpacity))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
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
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            control()
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: Constants.pickerWidth)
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
