import SwiftUI

public enum KodouTone: Sendable { case info, ok, warn, err, neutral
    var color: Color { switch self { case .info: KD.blue; case .ok: KD.green; case .warn: KD.yellow; case .err: KD.red; case .neutral: KD.dim } }
    var bg: Color { switch self { case .info: KD.blueBg; case .ok: KD.greenBg; case .warn: KD.yellowBg; case .err: KD.redBg; case .neutral: KD.ruleSoft } }
    var tag: String { switch self { case .info: "[INFO]"; case .ok: "[ OK ]"; case .warn: "[WARN]"; case .err: "[FAIL]"; case .neutral: "[NOTE]" } }
}

/// 通知の帯。何が起きたかと、どう直すかを文で書く。種類は色だけでなく [FAIL] のような文字でも示す。
/// エラーコードや生のログは消さずに、折りたたんで残す
public struct KodouAlert<Actions: View>: View {
    let tone: KodouTone
    let message: String
    let detailTitle: String?
    let detail: String?
    let actions: Actions
    let onClose: (() -> Void)?
    @StateObject private var open = KState(false)
    public init(_ tone: KodouTone, _ message: String, detailTitle: String? = nil, detail: String? = nil, onClose: (() -> Void)? = nil, @ViewBuilder actions: () -> Actions) {
        self.tone = tone; self.message = message; self.detailTitle = detailTitle; self.detail = detail; self.onClose = onClose; self.actions = actions()
    }
    public var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(tone.tag).font(.kdMono(12.5, weight: .bold)).foregroundStyle(tone.color).padding(.top, 2)
            VStack(alignment: .leading, spacing: 6) {
                Text(message).font(.kdRead(14)).foregroundStyle(KD.fg).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 8) { actions }
                if let detail {
                    Button { open.v.toggle() } label: {
                        Text("\(open.v ? "▾" : "▸") \(detailTitle ?? "詳しい内容")").font(.kdMono(12.5)).foregroundStyle(KD.dim).kodouHitTarget()
                    }.buttonStyle(.plain).accessibilityValue(open.v ? "開いています" : "閉じています")
                    if open.v {
                        Text(detail).font(.kdMono(12)).foregroundStyle(KD.fg).textSelection(.enabled)
                            .padding(.horizontal, 8).padding(.vertical, 6).frame(maxWidth: .infinity, alignment: .leading).background(KD.ruleSoft)
                    }
                }
            }
            Spacer(minLength: 0)
            if let onClose {
                Button(action: onClose) { Text("×").font(.kdMono(13)).foregroundStyle(KD.dim).frame(width: 24, height: 24).contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel("閉じる")
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(tone.bg)
        .overlay(Rectangle().strokeBorder(tone.color, lineWidth: 1))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(tone.tag)
    }
}

public extension KodouAlert where Actions == EmptyView {
    init(_ tone: KodouTone, _ message: String, detailTitle: String? = nil, detail: String? = nil, onClose: (() -> Void)? = nil) {
        self.init(tone, message, detailTitle: detailTitle, detail: detail, onClose: onClose) { EmptyView() }
    }
}

/// バッジ。塗り（solid）と枠（outline）。状態は色だけでなく記号や文字でも分かるようにする
public struct KodouBadge: View {
    let text: String
    let tone: KodouTone
    let solid: Bool
    public init(_ text: String, tone: KodouTone = .neutral, solid: Bool = true) { self.text = text; self.tone = tone; self.solid = solid }
    public var body: some View {
        let c: Color = tone == .neutral ? KD.selBg : tone.color
        Text(text).font(.kdMono(12)).lineLimit(1)
            .padding(.horizontal, 6).frame(height: 20)
            .foregroundStyle(solid ? (tone == .neutral ? KD.selFg : KD.on) : (tone == .neutral ? KD.dim : tone.color))
            .background(solid ? c : .clear)
            .overlay { if !solid { Rectangle().strokeBorder(tone == .neutral ? KD.rule : tone.color, lineWidth: 1) } }
    }
}

/// 件数の小さな札（赤）
public struct KodouCount: View {
    let n: Int
    public init(_ n: Int) { self.n = n }
    public var body: some View {
        Text("\(n)").font(.kdMono(12)).foregroundStyle(KD.on).padding(.horizontal, 4).frame(minWidth: 22, minHeight: 18).background(KD.red)
            .accessibilityLabel("\(n) 件")
    }
}

/// 点と文字の状態。● 動いている、◐ 起動中、■ 止まっている、○ 未設定
public struct KodouStatusDot: View {
    public enum State: Sendable { case running, starting, stopped, unset }
    let text: String
    let state: State
    public init(_ text: String, _ state: State) { self.text = text; self.state = state }
    public var body: some View {
        let (m, c): (String, Color) = switch state { case .running: ("●", KD.green); case .starting: ("◐", KD.yellow); case .stopped: ("■", KD.red); case .unset: ("○", KD.faint) }
        HStack(spacing: 6) { Text(m).font(.kdMono(13.5)).foregroundStyle(c); Text(text).font(.kdRead(13.5)).foregroundStyle(KD.fg) }
            .accessibilityElement(children: .combine)
    }
}

/// 起動ログの 1 行（[  OK  ] [ WARN ] [FAILED]）
public struct KodouBootLine: View {
    let tone: KodouTone
    let text: String
    public init(_ tone: KodouTone, _ text: String) { self.tone = tone; self.text = text }
    public var body: some View {
        let s: String = switch tone { case .ok: "  OK  "; case .warn: " WARN "; case .err: "FAILED"; default: "  ⠿   " }
        HStack(spacing: 0) {
            Text("[").foregroundStyle(KD.fg); Text(s).fontWeight(.bold).foregroundStyle(tone.color); Text("] ").foregroundStyle(KD.fg)
            Text(text).foregroundStyle(KD.fg)
        }
        .font(.kdMono(13)).lineSpacing(4)
    }
}

/// 空の状態。なぜ空なのかと、最初の 1 件を作る方法を書く
public struct KodouEmpty<Actions: View>: View {
    let icon: String
    let title: String
    let message: String
    let actions: Actions
    public init(icon: String = "box", title: String, message: String, @ViewBuilder actions: () -> Actions) {
        self.icon = icon; self.title = title; self.message = message; self.actions = actions()
    }
    public var body: some View {
        VStack(spacing: 8) {
            KodouIcon(icon, cell: 4, small: true, tone: true).foregroundStyle(KD.faint)
            Text(title).font(.kdRead(15, weight: .bold)).foregroundStyle(KD.fg)
            Text(message).font(.kdRead(14)).foregroundStyle(KD.dim).multilineTextAlignment(.center)
            HStack(spacing: 8) { actions }
        }
        .padding(.vertical, 28).padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
    }
}

/// LED の帯の 1 つの部分。hatch は同じ色の斜線（キャッシュなどの内訳。斜線は 1 本の帯に 1 種類まで）
public struct KodouLedPart {
    public let value: Double
    public let color: Color
    public let hatch: Bool
    public init(_ value: Double, color: Color = KD.accent, hatch: Bool = false) { self.value = value; self.color = color; self.hatch = hatch }
}

/// LED の帯（Web の ledBar と同じ決まり）。進捗バー・メーター・内訳が使う。
/// - 4pt のマスを 2pt あけて並べる（高さ 8pt）。量は点いたマスの数で見せ、数字も横に出す。
/// - unit: 1 マスの量。渡すとマスの数は max / unit に決まり、マスの幅は帯の幅に合わせて広がる。帯の近くに「1 マス 0.25 GB」と書き、
///   並べる帯どうしは unit と max をそろえる。unit が無いときは値・水準を 0〜1 の割合で渡す（max は 1）。
/// - 0 より大きい部分は最低 1 マス点ける。端数は最大剰余で配り、点けるマスの合計は変えない。
/// - 空いた所は塗らず、KD.ui の 2pt の細い線にする（スライダーの空いた溝と同じ）。
/// - warnAt / stopAt: 警告と停止の水準。マスの境目に 2pt の縦線（警告は KD.yellow で上に ▲、停止は KD.red で上に ■）。
///   警告の線から先は地を KD.redBg にする（警告が無ければ停止の線から先）。停止の線を超えて使った分は赤の斜線。
///   文で水準を言うなら帯にも線を引き、線の意味（▲ 警告 など）は帯の近くに文字でも書く
public struct KodouLedBar: View {
    let parts: [KodouLedPart]
    let max: Double
    let unit: Double?
    let warnAt: Double?
    let stopAt: Double?
    let height: CGFloat
    static let cell: CGFloat = 4, gap: CGFloat = 2
    public init(_ parts: [KodouLedPart], max: Double = 1, unit: Double? = nil, warnAt: Double? = nil, stopAt: Double? = nil, height: CGFloat = 8) {
        self.parts = parts; self.max = max; self.unit = unit; self.warnAt = warnAt; self.stopAt = stopAt; self.height = height
    }
    /// 1 色だけの帯（割合で渡す）
    public init(fraction: Double, color: Color = KD.accent, height: CGFloat = 8) {
        self.init([KodouLedPart(fraction, color: color)], height: height)
    }

    /// それぞれの部分に点けるマスの数。raw は「量 / 1 マスの量」。0 より大きい部分は最低 1 マス、端数は最大剰余で配り、
    /// 合計は raw の和を丸めた数（n まで）にする
    public static func cells(_ raw: [Double], limit n: Int) -> [Int] {
        let live = raw.indices.filter { raw[$0] > 0 }
        var c = raw.map { $0 > 0 ? Swift.max(1, Int($0.rounded(.down))) : 0 }
        let total = Swift.min(n, Swift.max(live.count, Int(raw.reduce(0, +).rounded())))
        var left = total - c.reduce(0, +)
        let frac = { (i: Int) in raw[i] - raw[i].rounded(.down) }
        let order = live.sorted { frac($0) > frac($1) }
        var k = 0
        while left > 0 && !order.isEmpty { c[order[k % order.count]] += 1; left -= 1; k += 1 }
        while left < 0 { guard let i = order.reversed().first(where: { c[$0] > 1 }) else { break }; c[i] -= 1; left += 1 }
        return c
    }

    var marks: Bool { warnAt != nil || stopAt != nil }

    public var body: some View {
        Canvas { ctx, size in
            let gap = Self.gap, top: CGFloat = marks ? 6 : 0, w = size.width
            let n = unit.map { Swift.max(1, Int((max / $0 - 1e-9).rounded(.up))) } ?? Swift.max(1, Int((w + gap) / (Self.cell + gap)))
            let pitch = unit != nil ? Swift.max(gap + 1, ((w + gap) / CGFloat(n)).rounded(.down)) : Self.cell + gap
            let cw = pitch - gap, per = unit ?? (1 / Double(n))
            let at = { (v: Double) in Swift.max(0, Swift.min(n, Int((v / per).rounded()))) }
            let edge = { (k: Int) -> CGFloat in k == 0 ? 0 : CGFloat(k) * pitch - gap }
            let end = CGFloat(n) * pitch - gap
            let cnt = Self.cells(parts.map { Swift.max(0, $0.value) / per }, limit: n)
            var lit: [KodouLedPart] = []
            for (i, p) in parts.enumerated() { lit += Array(repeating: p, count: cnt[i]) }
            let zoneK = warnAt.map(at) ?? stopAt.map(at), stopK = stopAt.map(at)
            if let z = zoneK, z < n { ctx.fill(Path(CGRect(x: edge(z), y: top, width: end - edge(z), height: height)), with: .color(KD.redBg)) }
            let on = Swift.min(n, lit.count)
            for i in 0..<on {
                let r = CGRect(x: CGFloat(i) * pitch, y: top, width: cw, height: height)
                let over = stopK.map { i >= $0 } ?? false
                if over || lit[i].hatch { ctx.fill(Self.hatch(r), with: .color(over ? KD.red : lit[i].color)) }
                else { ctx.fill(Path(r), with: .color(lit[i].color)) }
            }
            if on < n {
                let x = CGFloat(on) * pitch
                ctx.fill(Path(CGRect(x: x, y: top + (height / 2).rounded(.down) - 1, width: end - x, height: 2)), with: .color(KD.ui))
            }
            if let wa = warnAt {
                let x = edge(at(wa)), cx = x + 1
                ctx.fill(Path(CGRect(x: x, y: top - 2, width: 2, height: height + 4)), with: .color(KD.yellow))
                var t = Path()
                for r in 0..<4 { t.addRect(CGRect(x: cx - CGFloat(r) - 1, y: CGFloat(r), width: CGFloat(2 * r + 2), height: 1)) }   // ▲
                ctx.fill(t, with: .color(KD.yellow))
            }
            if let k = stopK {
                let x = edge(k)
                ctx.fill(Path(CGRect(x: x, y: top - 2, width: 2, height: height + 4)), with: .color(KD.red))
                ctx.fill(Path(CGRect(x: x - 2, y: 0, width: 6, height: 4)), with: .color(KD.red))   // ■
            }
        }
        .frame(height: height + (marks ? 8 : 0))
        .accessibilityHidden(true)
    }

    /// 1pt の点を斜めに並べた斜線（Web の ledBar と同じ模様）
    static func hatch(_ r: CGRect) -> Path {
        var p = Path()
        for yy in 0..<Int(r.height) { var xx = yy % 3; while CGFloat(xx) < r.width { p.addRect(CGRect(x: r.minX + CGFloat(xx), y: r.minY + CGFloat(yy), width: 1, height: 1)); xx += 3 } }
        return p
    }
}

/// 進捗バー。割合だけでなく、件数・かかった時間・今の対象を出す。手順があるものは今どこかを並べる
public struct KodouProgress: View {
    let label: String
    let done: Int, total: Int
    let meta: String
    let steps: [String]
    let current: Int
    let unit: Int?
    /// unit: 1 マスの件数。渡すとマスの数は total / unit に決まる（帯の幅に収まる数にする）。meta などに「1 マス 1 ファイル」と書く
    public init(_ label: String, done: Int, total: Int, meta: String = "", steps: [String] = [], current: Int = 0, unit: Int? = nil) {
        self.label = label; self.done = done; self.total = total; self.meta = meta; self.steps = steps; self.current = current; self.unit = unit
    }
    public var body: some View {
        let f = total == 0 ? 0 : Double(done) / Double(total)
        VStack(alignment: .leading, spacing: 4) {
            HStack { Text(label).foregroundStyle(KD.dim); Spacer(); Text("\(Int(f * 100))%").fontWeight(.bold) }.font(.kdMono(13))
            if let unit { KodouLedBar([KodouLedPart(Double(done))], max: Double(total), unit: Double(unit)) } else { KodouLedBar(fraction: f) }
            if !meta.isEmpty { Text(meta).font(.kdMono(12.5)).foregroundStyle(KD.dim).lineLimit(1) }
            if !steps.isEmpty {
                HStack(spacing: 8) {
                    ForEach(steps.indices, id: \.self) { i in
                        if i > 0 { Text("—").foregroundStyle(KD.faint) }
                        Text(i < current ? "✓ \(steps[i])" : i == current ? "▸ \(steps[i])" : steps[i])
                            .fontWeight(i == current ? .bold : .regular)
                            .foregroundStyle(i < current ? KD.green : i == current ? KD.blue : KD.faint)
                    }
                }.font(.kdMono(13)).padding(.top, 4)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(done) / \(total)、\(Int(f * 100))%。\(meta)" + (steps.isEmpty ? "" : "。今は \(steps[min(current, steps.count - 1)])"))
    }
}

/// スピナー。1 秒未満で終わる処理には出さない（delay）。1 秒を超えたら、何をしているかと件数か経過時間を添える。
/// 窓が見えていないあいだと、動きを減らす設定のときは回さない
public struct KodouSpinner: View {
    let text: String
    let detail: (TimeInterval) -> String
    let delay: TimeInterval
    @StateObject private var watch = KodouWindowWatch()
    @StateObject private var start = KState(Date())
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    static let frames = Array("⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏")
    public init(_ text: String, delay: TimeInterval = 1, detail: @escaping (TimeInterval) -> String = { String(format: "%.1f秒", $0) }) {
        self.text = text; self.delay = delay; self.detail = detail
    }
    public var body: some View {
        TimelineView(.animation(minimumInterval: reduceMotion ? 1 : 0.1, paused: !watch.visible)) { ctx in
            let t = max(0, ctx.date.timeIntervalSince(start.v))
            if delay <= 0 || t >= delay {
                HStack(spacing: 8) {
                    Text(reduceMotion || !watch.visible ? "⠿" : String(Self.frames[Int(t * 10) % Self.frames.count])).foregroundStyle(KD.blue).frame(width: 10)
                    Text(text).foregroundStyle(KD.fg)
                    Text(detail(t)).foregroundStyle(KD.fg)
                }
                .font(.kdMono(13))
            }
        }
        .background(KodouWindowReader { watch.attach($0) })
        .accessibilityElement(children: .combine)
        .accessibilityLabel(text)
        .onAppear { start.v = Date() }
    }
}

/// メーター。使った量を LED の帯で見せ、数字は実際の値で書く。境目を超えたことは色に加えて「注意」「危険」の文字でも出す
public struct KodouMeter: View {
    let label: String
    let value: Double, max: Double
    let text: String
    let warn: Double, danger: Double
    let note: String?
    let unit: Double?
    /// unit: 1 マスの量（value・max と同じ単位）。渡すと数えられる帯になる。並べるメーターの近くに「1 マス 0.5G」と書く
    public init(_ label: String, value: Double, max: Double, text: String, warn: Double = 0.8, danger: Double = 0.85, note: String? = nil, unit: Double? = nil) {
        self.label = label; self.value = value; self.max = max; self.text = text; self.warn = warn; self.danger = danger; self.note = note; self.unit = unit
    }
    public var body: some View {
        let f = max == 0 ? 0 : value / max
        let state: (String, Color)? = f >= danger ? ("危険", KD.red) : f >= warn ? ("注意", KD.yellow) : nil
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Text(label).font(.kdMono(13, weight: .bold)).foregroundStyle(KD.cyan).frame(width: 36, alignment: .leading)
                if let unit { KodouLedBar([KodouLedPart(value, color: state?.1 ?? KD.accent)], max: max, unit: unit, height: 10) }
                else { KodouLedBar(fraction: f, color: state?.1 ?? KD.accent, height: 10) }
                Text(text).font(.kdMono(13)).foregroundStyle(KD.fg).frame(minWidth: 72, alignment: .trailing)
                Text(state?.0 ?? "").font(.kdMono(13, weight: .bold)).foregroundStyle(state?.1 ?? .clear).frame(width: 30, alignment: .leading)
            }
            if let note { Text(note).font(.kdRead(12)).foregroundStyle(KD.dim).padding(.leading, 44) }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(text)、\(Int(f * 100))%" + (state.map { "、\($0.0)" } ?? ""))
    }
}
