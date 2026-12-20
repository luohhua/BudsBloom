import SwiftUI
import AppKit

struct ListeningSurface<S:Shape>:ViewModifier {
    let selected:Bool
    let shape:S
    private let transparencyOverride:Bool?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(selected:Bool,shape:S,reduceTransparency:Bool?=nil) {
        self.selected=selected; self.shape=shape; self.transparencyOverride=reduceTransparency
    }

    @ViewBuilder func body(content:Content) -> some View {
        if transparencyOverride ?? reduceTransparency {
            content.background(selected ? Color.accentColor : Color(nsColor:.controlBackgroundColor),in:shape)
        } else {
            #if compiler(>=6.2)
            if #available(macOS 26, *) {
                content.glassEffect(selected ? .regular.tint(.accentColor).interactive() : .regular.interactive(), in: shape)
            } else {
                content.background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.regularMaterial),in:shape)
            }
            #else
            content.background(selected ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.regularMaterial),in:shape)
            #endif
        }
    }
}

struct BluetoothStatusButton: View {
    let connected: Bool
    let actionLabel: String
    let state: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            BluetoothGlyph(connected: connected).frame(width: 28, height: 28)
        }
        .bloomButton().buttonBorderShape(.circle)
        .accessibilityLabel(actionLabel).accessibilityValue(state)
        .help(state + " · " + actionLabel)
    }
}

extension View {
    @ViewBuilder func bloomButton(prominent:Bool=false) -> some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) {
            if prominent { buttonStyle(.glassProminent) } else { buttonStyle(.glass) }
        } else { classicButton(prominent) }
        #else
        classicButton(prominent)
        #endif
    }
    @ViewBuilder private func classicButton(_ prominent:Bool) -> some View {
        if prominent { buttonStyle(.borderedProminent) } else { buttonStyle(.bordered) }
    }
}
struct BloomGroup<Content:View>:View {
    @ViewBuilder var content: () -> Content
    @ViewBuilder var body:some View {
        #if compiler(>=6.2)
        if #available(macOS 26, *) { GlassEffectContainer(spacing:8) { content() } }
        else { content() }
        #else
        content()
        #endif
    }
}
