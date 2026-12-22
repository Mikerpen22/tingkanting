import SwiftUI
import WidgetKit

/// The hand tries on what's tapped, so nothing here needs explaining.
struct SettingsView: View {
    private static let site = URL(string: "https://mikerpen22.github.io/tingkanting/")!

    @AppStorage(Paint.key, store: AppGroup.defaults) private var paint = Paint.ocean
    @State private var icon = AppIcon.current
    @State private var cheers = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 48) {
                    VStack(spacing: 28) {
                        PalmHeader(pose: .greeting, title: "我穿哪個顏色好看？", cheers: cheers, height: 168)
                        paints
                    }
                    icons
                    about
                }
                .padding(24)
            }
            .paper()
            .toolbarVisibility(.hidden, for: .navigationBar)
        }
        .sensoryFeedback(.selection, trigger: cheers)
    }

    /// The colour being worn is awake with its hand up. The rest are asleep.
    private var paints: some View {
        HStack(spacing: 12) {
            ForEach(Paint.allCases, id: \.self) { choice in
                Button {
                    paint = choice
                    cheers += 1
                    WidgetCenter.shared.reloadAllTimelines()
                } label: {
                    Swatch(paint: choice, isWorn: choice == paint).contentShape(.rect)
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel(choice.name)
                .accessibilityAddTraits(choice == paint ? .isSelected : [])
            }
        }
        .animation(.spring(duration: 0.42, bounce: 0.36), value: paint)
    }

    private var icons: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("圖示").font(.title.weight(.semibold)).accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 20), count: 3), spacing: 20) {
                ForEach(AppIcon.allCases, id: \.self) { choice in
                    Button {
                        icon = choice
                        cheers += 1
                        Task {
                            await choice.use()
                            icon = .current
                        }
                    } label: {
                        IconArt(icon: choice)
                            .clipShape(IconMask())
                            .overlay(alignment: .bottomTrailing) { if choice == icon { Tick() } }
                    }
                    .buttonStyle(PressableStyle())
                    .accessibilityLabel(choice.name)
                    .accessibilityAddTraits(choice == icon ? .isSelected : [])
                }
            }
            .animation(.spring(duration: 0.36, bounce: 0.4), value: icon)
        }
    }

    private var about: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 28) { pages }
                VStack(spacing: 0) { pages }
            }
            Text("停看聽不是政府的 app。")
        }
        .foregroundStyle(Color(.quiet))
    }

    @ViewBuilder private var pages: some View {
        Link(destination: Self.site) { Text("使用說明").frame(minHeight: 44) }
        Link(destination: Self.site.appending(path: "privacy.html")) { Text("隱私權").frame(minHeight: 44) }
        NavigationLink { SourcesView() } label: { Text("資料來源").frame(minHeight: 44) }
    }
}

private struct Swatch: View {
    let paint: Paint
    let isWorn: Bool

    var body: some View {
        GeometryReader { proxy in
            let unit = proxy.size.width / PalmShape.box.width
            PalmShape(open: isWorn ? 1 : 0).fill(PalmPose.Dye.gradient(paint.colors))
            ForEach([68.0, 100], id: \.self) { x in
                Group {
                    if isWorn {
                        PalmEye(gaze: CGPoint(x: 0, y: -4), unit: unit)
                    } else {
                        Smile().stroke(.white, style: StrokeStyle(lineWidth: 6 * unit, lineCap: .round)).frame(width: 22 * unit, height: 9 * unit).scaleEffect(y: -1)
                    }
                }
                .position(x: x * unit, y: (isWorn ? 115 : 110) * unit)
            }
        }
        .aspectRatio(PalmShape.box, contentMode: .fit)
    }
}

private struct Tick: View {
    var body: some View {
        Image(systemName: "checkmark.circle.fill")
            // Fixed, or at large text sizes it would cover the picture it marks.
            .font(.system(size: 28, weight: .semibold))
            .foregroundStyle(Color(.onFill), .tint)
            .background(Color(.paper), in: .circle.inset(by: -3))
            .offset(x: 8, y: 8)
            .transition(.scale.combined(with: .opacity))
    }
}

private struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { configuration.label.pressed(configuration.isPressed) }
}

/// The corner iOS cuts on the Home Screen, at any size.
private struct IconMask: Shape {
    func path(in rect: CGRect) -> Path { RoundedRectangle(cornerRadius: rect.width * 0.25, style: .continuous).path(in: rect) }
}

@MainActor
extension AppIcon {
    fileprivate static var current: AppIcon { UIApplication.shared.alternateIconName.flatMap(AppIcon.init(rawValue:)) ?? .palm }

    /// iOS tells the person itself once it's done.
    fileprivate func use() async { try? await UIApplication.shared.setAlternateIconName(self == .palm ? nil : rawValue) }
}

extension Paint {
    fileprivate var name: String {
        switch self {
        case .ocean: "海藍"
        case .sky: "天藍"
        case .violet: "紫色"
        case .orchid: "蘭花紫"
        }
    }
}
