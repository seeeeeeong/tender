import SwiftUI
import TenderDomain
import TenderPresentation

struct DisplayOptionsView: View {
    let options: DisplayOptions
    let setMode: (StreamMode) -> Void
    let setTextSize: (TextSize) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Grid(horizontalSpacing: 8) {
                GridRow {
                    ForEach(options.tiles) { tile in
                        ModeTileView(tile: tile) {
                            setMode(tile.mode)
                        }
                    }
                }
            }
            if options.showsTextSize {
                HStack {
                    Text("Text size")
                    Spacer()
                    TextSizeControl(segments: options.textSizes, select: setTextSize)
                }
            }
            if let hint = options.shortcutHint {
                HStack {
                    Text(hint.title)
                    Spacer()
                    Text(hint.keys)
                        .monospaced()
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }
}

private struct ModeTileView: View {
    let tile: DisplayOptions.ModeTile
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 6) {
                ModeGlyph(mode: tile.mode)
                Text(tile.title)
                    .fontWeight(.semibold)
                Text(tile.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(Color(nsColor: .controlBackgroundColor), in: shape)
            .overlay {
                shape.strokeBorder(
                    tile.isSelected ? Color.accentColor : Color.primary.opacity(0.12),
                    lineWidth: tile.isSelected ? 2 : 1
                )
            }
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(tile.isSelected ? .isSelected : [])
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
    }
}

private struct ModeGlyph: View {
    let mode: StreamMode

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 2)
                .stroke(.primary, lineWidth: 1.5)
                .frame(width: 26, height: 18)
                .position(x: 14, y: 12)
            phone
                .frame(width: 12, height: 17)
                .position(x: 37, y: 14.5)
        }
        .frame(width: 44, height: 26)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var phone: some View {
        switch mode {
        case .extend:
            RoundedRectangle(cornerRadius: 2)
                .fill(Color.accentColor)
        case .mirror:
            ZStack {
                RoundedRectangle(cornerRadius: 2)
                    .stroke(.primary, lineWidth: 1.5)
                Rectangle()
                    .fill(.secondary.opacity(0.5))
                    .frame(width: 8, height: 6)
            }
        }
    }
}

private struct TextSizeControl: View {
    private static let baseGlyphSize = 11.0

    let segments: [DisplayOptions.TextSizeSegment]
    let select: (TextSize) -> Void

    var body: some View {
        HStack(spacing: 2) {
            ForEach(segments) { segment in
                Button {
                    select(segment.textSize)
                } label: {
                    Text("A")
                        .font(.system(size: Self.baseGlyphSize * segment.glyphScale))
                        .frame(width: 28, height: 18)
                        .background {
                            if segment.isSelected {
                                RoundedRectangle(cornerRadius: 5, style: .continuous)
                                    .fill(Color(nsColor: .controlBackgroundColor))
                                    .shadow(color: .black.opacity(0.15), radius: 1, y: 1)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(segment.title)
                .accessibilityLabel(segment.title)
                .accessibilityAddTraits(segment.isSelected ? .isSelected : [])
            }
        }
        .padding(2)
        .background(.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
    }
}
