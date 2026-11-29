import SwiftUI

/// 内訳。全体のうち何が使っているかを、持ち主ごとに 1 行 1 本の LED の帯で見せる（htop の行と同じ形）。
/// どの行も同じ物差し（1 マスの量 unit、帯の幅いっぱいが max）で描くので、マスを数えれば比べられる。
/// 色を付けるのは KD.series1〜series3 の 3 つまでにし、残りは KD.seriesOther にまとめる。同じ仲間は同じ色の斜線で分けてよい。
/// 全体の帯（使用中・キャッシュ・空きと、警告・停止の線）は、上に KodouLedBar で置く
public struct KodouBreakdown: View {
    public struct Row {
        let name: String
        let value: Double
        let text: String
        let color: Color
        let hatch: Bool
        public init(_ name: String, value: Double, text: String, color: Color = KD.seriesOther, hatch: Bool = false) {
            self.name = name; self.value = value; self.text = text; self.color = color; self.hatch = hatch
        }
    }
    let title: String
    let rows: [Row]
    let unit: Double
    let max: Double
    let unitText: String
    /// title は「使用中 14.5 GB の内訳」、unitText は「1 マス 0.25 GB」のように書く
    public init(_ title: String, rows: [Row], unit: Double, max: Double, unitText: String) {
        self.title = title; self.rows = rows; self.unit = unit; self.max = max; self.unitText = unitText
    }
    public var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text(title); Spacer(); Text(unitText) }
                .font(.kdMono(12)).foregroundStyle(KD.faint)
                .padding(.bottom, 2)
                .overlay(alignment: .bottom) { Rectangle().fill(KD.ruleSoft).frame(height: 1) }
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 6) {
                ForEach(rows.indices, id: \.self) { i in
                    let r = rows[i]
                    GridRow {
                        HStack(spacing: 8) { KodouSwatch(color: r.color, hatch: r.hatch); Text(r.name).lineLimit(1) }
                        KodouLedBar([KodouLedPart(r.value, color: r.color, hatch: r.hatch)], max: max, unit: unit)
                            .frame(maxWidth: .infinity)
                        Text(r.text).frame(minWidth: 56, alignment: .trailing)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(r.name)
                    .accessibilityValue(r.text)
                }
            }
            .font(.kdMono(13)).foregroundStyle(KD.fg)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(title)
    }
}

/// 凡例の 10pt の四角。hatch は斜線、groove は空きの細い線
public struct KodouSwatch: View {
    let color: Color
    let hatch: Bool
    let groove: Bool
    public init(color: Color, hatch: Bool = false, groove: Bool = false) { self.color = color; self.hatch = hatch; self.groove = groove }
    public var body: some View {
        Canvas { ctx, size in
            let r = CGRect(origin: .zero, size: size)
            if groove { ctx.fill(Path(CGRect(x: 0, y: size.height / 2 - 1, width: size.width, height: 2)), with: .color(KD.ui)) }
            else if hatch { ctx.fill(KodouLedBar.hatch(r), with: .color(color)) }
            else { ctx.fill(Path(r), with: .color(color)) }
        }
        .frame(width: 10, height: 10)
        .accessibilityHidden(true)
    }
}
