import Cocoa
import SwiftUI

private let ocean = Color(red:0.04, green:0.52, blue:0.54)
private let amber = Color(red:0.96, green:0.56, blue:0.10)

struct SettingsView: View {
    @ObservedObject var app: Glide

    private func preference<T>(_ key: ReferenceWritableKeyPath<Glide,T>) -> Binding<T> {
        Binding(get:{app[keyPath:key]}, set:{ app[keyPath:key] = $0; app.sync() })
    }

    private func row(_ c: Control) -> some View {
        HStack(spacing:12) {
            let tint = c == .volume ? ocean : amber
            Image(systemName:c.symbol).font(.system(size:17,weight:.medium)).foregroundStyle(tint)
                .frame(width:36,height:36).background(tint.opacity(0.12),in:RoundedRectangle(cornerRadius:10))
            VStack(alignment:.leading,spacing:2) {
                Text(c.rawValue).font(.system(size:14,weight:.semibold))
                Text(app.readings[c] ?? "—").monospacedDigit().foregroundStyle(.secondary).font(.system(size:12))
            }
            Spacer()
            let current = c == .volume ? app.volume : app.brightness
            if app.recording == c {
                Button("Cancel") { app.cancel() }
            } else {
                Menu {
                    ForEach(Key.allCases,id:\.self) { key in
                        Button(key.label) { app.assign(c,key) }
                    }
                    Divider()
                    Button("Record shortcut…") {
                        DispatchQueue.main.async { app.record(c) }
                    }
                } label: { Text(current.label) }
                .frame(width:137).controlSize(.large).accessibilityLabel(c.rawValue+" shortcut, "+current.label)
                .disabled(app.recording != nil)
            }
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:16) {
            HStack(spacing:12) {
                Image(systemName:"slider.vertical.3").font(.system(size:23,weight:.semibold))
                    .foregroundStyle(.white).frame(width:46,height:46)
                    .background(LinearGradient(colors:[ocean,.init(red:0.05,green:0.27,blue:0.36)],
                                               startPoint:.topLeading,endPoint:.bottomTrailing),
                                in: RoundedRectangle(cornerRadius:13))
                VStack(alignment:.leading,spacing:2) {
                    Text("Glide").font(.system(size:24,weight:.bold,design:.rounded))
                    HStack(spacing:5) {
                        Circle().fill(app.active ? .green : app.enabled ? .orange : .gray).frame(width:7,height:7)
                        Text(!app.enabled ? "Paused" : app.active ? "Active" : app.granted ? "Connecting…" : "Setup needed")
                            .font(.system(size:12,weight:.medium)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Toggle("Enable gestures",isOn:preference(\.enabled)).labelsHidden().toggleStyle(.switch).tint(ocean)
            }
            Text("Hold a key and swipe with two fingers. Swipe up to \(app.reverse ? "decrease" : "increase") and down to \(app.reverse ? "increase" : "decrease").")
                .font(.system(size:14)).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
            VStack(spacing:12) {
                row(.volume)
                Divider()
                row(.brightness)
                Divider()
                if app.recording != nil {
                    Text("Press a key or combination. Esc cancels.").font(.callout).foregroundStyle(ocean)
                } else {
                    HStack {
                        Text("Hold keys to adjust").foregroundStyle(.secondary)
                        Spacer()
                        Button("Reset shortcuts") { app.resetKeys() }.buttonStyle(.link)
                            .disabled(app.volume == .option && app.brightness == .control)
                    }.font(.callout)
                    if app.volume.code != nil || app.brightness.code != nil {
                        Text("Regular keys still type or trigger their usual action. Use modifiers to avoid this.").font(.caption).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    }
                }
            }.padding(14).background(.background.opacity(0.65),in:RoundedRectangle(cornerRadius:16))
            VStack(spacing:7) {
                HStack {
                    Text("Sensitivity").fontWeight(.medium)
                    Spacer()
                    Text(String(format:"%.2f×",app.speed)).monospacedDigit().foregroundStyle(.secondary)
                }
                Slider(value:preference(\.speed),in:0.25...2,step:0.05).tint(ocean).accessibilityLabel("Sensitivity")
            }
            VStack(alignment:.leading,spacing:9) {
                Toggle("Reverse swipe direction",isOn:preference(\.reverse))
                Toggle("Show level on screen",isOn:preference(\.showHUD))
                Toggle("Open at login",isOn:Binding(get:{app.login},set:app.setLogin))
                if !app.loginNote.isEmpty { Text(app.loginNote).font(.caption) }
            }.tint(ocean)
            if !app.granted {
                VStack(alignment:.leading,spacing:9) {
                    Label("Allow Accessibility access",systemImage:"hand.raised.fill").fontWeight(.semibold)
                    Text("Turn on Glide in Accessibility so it can intercept modified swipes across apps. Glide only listens for scrolling.")
                        .font(.system(size:12.5)).lineSpacing(2).fixedSize(horizontal:false,vertical:true)
                    Button("Open Accessibility Settings…",action:app.askAccess)
                        .buttonStyle(.borderedProminent).controlSize(.large).tint(ocean)
                }.frame(maxWidth:.infinity,alignment:.leading).padding(14)
                    .background(ocean.opacity(0.09),in:RoundedRectangle(cornerRadius:15))
            } else if !app.active && app.enabled {
                Text("If Glide stays disconnected, quit and reopen it.").font(.callout)
            }
            HStack {
                Button("Quit Glide") { NSApp.terminate(nil) }.buttonStyle(.plain).foregroundStyle(.secondary)
                    .keyboardShortcut("q",modifiers:.command)
                Spacer()
                Button("Done") { NSApp.keyWindow?.orderOut(nil) }.keyboardShortcut(.defaultAction).tint(ocean)
            }
        }.padding(.horizontal,23).padding(.top,37).padding(.bottom,18)
            .frame(width:386).fixedSize(horizontal:false,vertical:true)
    }
}

private struct Meter: View {
    let control: Control
    let level: Double?
    var body: some View {
        HStack(spacing:13) {
            Image(systemName:control == .volume && level == 0 ? "speaker.slash.fill" : control.symbol)
                .font(.system(size:17,weight:.semibold)).frame(width:23)
            if let level {
                GeometryReader { proxy in
                    ZStack(alignment:.leading) {
                        Capsule().fill(.white.opacity(0.2))
                        Capsule().fill(control == .volume ? Color.mint : Color.yellow)
                            .frame(width:proxy.size.width*level)
                    }
                }.frame(width:132,height:7)
                Text("\(Int((level*100).rounded()))%").monospacedDigit().fontWeight(.semibold)
                    .frame(width:43,alignment:.trailing)
            } else { Text("\(control.rawValue) unavailable").fontWeight(.medium) }
        }.foregroundStyle(.white).frame(width:264,height:52).background(.black.opacity(0.84),in:Capsule())
    }
}

final class Overlay {
    private var panel: NSPanel?
    private var host: NSHostingView<Meter>?
    private var dismiss: DispatchWorkItem?
    func show(_ control: Control, _ level: Double?) {
        let meter = Meter(control:control,level:level)
        if panel == nil {
            let panel = NSPanel(contentRect:NSRect(x:0,y:0,width:264,height:52),styleMask:[.borderless,.nonactivatingPanel],
                                backing:.buffered,defer:false)
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.ignoresMouseEvents = true
            panel.hidesOnDeactivate = false
            panel.level = .statusBar
            panel.collectionBehavior = [.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
            host = NSHostingView(rootView:meter)
            panel.contentView = host
            self.panel = panel
        }
        guard let panel else { return }
        host?.rootView = meter
        if !panel.isVisible, let screen = NSScreen.screens.first(where:{ $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main {
            let f = screen.visibleFrame
            panel.setFrameOrigin(NSPoint(x:f.midX-132,y:f.minY+48))
            panel.orderFrontRegardless()
        }
        dismiss?.cancel()
        let item = DispatchWorkItem { [weak panel] in panel?.orderOut(nil) }
        dismiss = item
        DispatchQueue.main.asyncAfter(deadline:.now()+0.85,execute:item)
    }
}
