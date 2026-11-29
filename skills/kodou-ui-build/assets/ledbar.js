/* LED の帯（Kodou-ui の ledBar）。依存なし。進捗バー・メーター・内訳はこれで描く。
   - 4px のマスを 2px あけて並べる（高さ 8px）。量は点いたマスの数で見せ、数字も横に出す。
   - unit: 1 マスの量（0.25 なら 1 マス 0.25 GB）。渡すとマスの数は max / unit に決まり、マスの幅は帯の幅に合わせて広がる。
     数えられるよう、帯の近くに「1 マス 0.25 GB」と書く。並べる帯どうしは unit と max をそろえる。
     unit を渡したときは value・max・warnAt・stopAt・projected・elapsed をすべて同じ単位の量で渡す。渡さないときは 0〜1 の割合。
     幅が足りずにマスが 1px より細くなるなら、unit を大きくする。
   - 0 より大きい部分は最低 1 マス点ける。端数は最大剰余で配り、点けるマスの合計（全体の量 / unit を丸めた数）は変えない。
   - 空いた所は塗らない。--ui の 2px の細い線にする（スライダーの空いた溝と同じ）。rest: 'track' なら薄いマスを並べる。
   - 内訳（キャッシュ、眠っている分など）は同じ色の斜線で、色だけでなく形でも分ける。斜線は 1 本の帯に 1 種類まで。
   - warnAt / stopAt: 警告と停止の水準。マスの境目に 2px の縦線を引く（警告は --yellow で上に ▲、停止は --red で上に ■）。
     警告の線から先は地を --red-bg にする（警告が無ければ停止の線から先）。停止の線を超えて使った分は赤の斜線。
     文で水準を言うなら、帯にも必ず線を引く。線の意味（▲ 警告 など）は帯の近くに文字でも書く。
   - projected: この調子で進んだときの見込み。中を抜いた枠のマスで延ばす。
   - elapsed: 時間の経過。上に小さな ▼ を置く。
   1 枚の canvas に、整数の位置で、にじまないように描く。色はトークン（CSS 変数）から読むので、明るい地と暗い地の両方で使える。
   戻り値は { n: マスの数, x(量): その量のマスの境目の位置（px） }。帯の下に文字を置くときに使う。

   使い方:
     ledBar(canvas, { segs: [{ value: done }], unit: 1, max: total });                 // 進捗（1 マス 1 件）
     ledBar(canvas, { segs: [{ value: 13.6, color: 'var(--yellow)' }], unit: 0.25, max: 16 });   // 境目を超えたメーター（色に加えて「注意」の文字も横に出す）
     ledBar(canvas, { segs: [{ value: 14.5, color: 'var(--fg)' }, { value: 11.2, color: 'var(--ui)', hatch: true }],
                      unit: 0.5, max: 32, warnAt: 28, stopAt: 30 });                    // 使用中・キャッシュ・空きと、警告と停止の水準
     ledBar(canvas, { segs: [{ value: 1.2, color: 'var(--series-1)' }], unit: 0.25, max: 14.5 });   // 内訳の 1 行
     ledBar(canvas, { segs: [{ value: 0.48 }, { value: 0.14, hatch: true }], projected: 0.85, stopAt: 0.85, elapsed: 0.62 });   // 割合で渡す
   大きさが変わったら描き直す: new ResizeObserver(() => ledBar(canvas, opts)).observe(canvas)
*/
function ledBar(cv, { segs = [], unit = null, max = 1, projected = null, warnAt = null, stopAt = null, elapsed = null, rest = 'groove', cell = 4, gap = 2, height = 8 } = {}) {
  const css = getComputedStyle(cv);
  const tok = (v, fb) => { const m = /^var\((--[\w-]+)\)$/.exec(v || ''); return m ? (css.getPropertyValue(m[1]).trim() || fb) : (v || fb) };
  const accent = tok('var(--accent)', '#0058A0'), red = tok('var(--red)', '#BE3F0E'), yellow = tok('var(--yellow)', '#8A5800'), fg = tok('var(--fg)', '#20242B');
  const ui = tok('var(--ui)', '#84878D'), track = tok('var(--rule-soft)', 'rgba(32,36,43,.10)'), zone = tok('var(--red-bg)', 'rgba(190,63,14,.10)');
  const marks = warnAt != null || stopAt != null;
  const w = cv.clientWidth, top = elapsed != null || marks ? 6 : 0, H = top + height + (marks ? 2 : 0), dpr = Math.min(2, devicePixelRatio || 1);
  cv.style.height = H + 'px'; cv.width = Math.round(w * dpr); cv.height = Math.round(H * dpr);
  const ctx = cv.getContext('2d'); ctx.setTransform(dpr, 0, 0, dpr, 0, 0); ctx.imageSmoothingEnabled = false; ctx.clearRect(0, 0, w, H);
  // マスの数と間隔。unit があれば数を max / unit に決め、幅に合わせてマスを広げる
  const n = unit ? Math.max(1, Math.ceil(max / unit - 1e-9)) : Math.max(1, Math.floor((w + gap) / (cell + gap)));
  const pitch = unit ? Math.max(gap + 1, Math.floor((w + gap) / n)) : cell + gap, cw = pitch - gap, per = unit || 1 / n;
  const at = v => Math.max(0, Math.min(n, Math.round(v / per)));          // 量 → マスの数
  const edge = k => k === 0 ? 0 : k * pitch - gap;                        // k マス目の手前の隙間の左端
  // 点けるマスの数: 0 より大きい部分は最低 1 マス、端数は最大剰余で配り、合計は全体を丸めた数のまま
  const raw = segs.map(s => Math.max(0, s.value || 0) / per), live = raw.map((r, i) => i).filter(i => raw[i] > 0);
  const frac = i => raw[i] - Math.floor(raw[i]);
  const cnt = raw.map(r => r > 0 ? Math.max(1, Math.floor(r)) : 0);
  let left = Math.min(n, Math.max(live.length, Math.round(raw.reduce((a, b) => a + b, 0)))) - cnt.reduce((a, b) => a + b, 0);
  const byFrac = live.slice().sort((a, b) => frac(b) - frac(a));
  for (let k = 0; left > 0 && byFrac.length; k = (k + 1) % byFrac.length) { cnt[byFrac[k]]++; left-- }
  while (left < 0) { const i = byFrac.slice().reverse().find(j => cnt[j] > 1); if (i == null) break; cnt[i]--; left++ }
  const lit = []; segs.forEach((s, i) => { for (let j = 0; j < cnt[i]; j++) lit.push(s) });
  const hatch = (x, y, ww, hh, c) => { ctx.fillStyle = c; for (let yy = 0; yy < hh; yy++) for (let xx = yy % 3; xx < ww; xx += 3) ctx.fillRect(x + xx, y + yy, 1, 1) };
  const zoneK = warnAt != null ? at(warnAt) : stopAt != null ? at(stopAt) : null, stopK = stopAt != null ? at(stopAt) : null;
  if (zoneK != null && zoneK < n) { ctx.fillStyle = zone; ctx.fillRect(edge(zoneK), top, n * pitch - gap - edge(zoneK), height) }
  const pk = projected != null ? at(projected) : 0, on = Math.min(n, lit.length);
  for (let i = 0; i < n; i++) {
    const x = i * pitch;
    if (i < on) { const s = lit[i], c = tok(s.color, accent), over = stopK != null && i >= stopK; if (over || s.hatch) hatch(x, top, cw, height, over ? red : c); else { ctx.fillStyle = c; ctx.fillRect(x, top, cw, height) } }
    else if (i < pk) { ctx.globalAlpha = .8; ctx.strokeStyle = accent; ctx.lineWidth = 1; ctx.strokeRect(x + .5, top + .5, cw - 1, height - 1); ctx.globalAlpha = 1 }
    else if (rest === 'track') { ctx.fillStyle = track; ctx.fillRect(x, top, cw, height) }
  }
  const g0 = Math.max(on, pk);
  if (rest === 'groove' && g0 < n) { ctx.fillStyle = ui; ctx.fillRect(g0 * pitch, top + Math.floor(height / 2) - 1, n * pitch - gap - g0 * pitch, 2) }
  const line = (k, c) => { ctx.fillStyle = c; ctx.fillRect(edge(k), top - 2, 2, height + 4); return edge(k) + 1 };
  if (warnAt != null) { const cx = line(at(warnAt), yellow); for (let r = 0; r < 4; r++) ctx.fillRect(cx - r - 1, r, 2 * r + 2, 1) }   // ▲
  if (stopAt != null) { const cx = line(stopK, red); ctx.fillRect(cx - 3, 0, 6, 4) }                                                  // ■
  if (elapsed != null) { ctx.fillStyle = fg; const cx = edge(at(elapsed)) + 1; for (let k = 0; k < 4; k++) ctx.fillRect(cx - (3 - k), k, 7 - 2 * k, 1) }
  return { n, x: v => edge(at(v)) + 1 };
}
