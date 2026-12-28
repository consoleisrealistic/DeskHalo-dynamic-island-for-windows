.pragma library
// The words of one lyric line with the time each one starts and ends. Real word times are used when the song has them.
function split(ls, st, cues, i) {
    if (i < 0 || i >= ls.length || !ls[i]) return []
    var ws = ls[i].split(/\s+/).filter(function (x) { return x.length > 0 })
    if (!ws.length) return []
    var s0 = st[i], n = ws.length, gap = (i + 1 < st.length ? st[i + 1] : s0 + 6) - s0
    var cu = i < cues.length ? cues[i] : [], out = [], j
    if (cu && cu.length === n) {
        for (j = 0; j < n; j++) out.push({ w: ws[j], s: cu[j], e: j + 1 < n ? Math.max(cu[j] + .08, cu[j + 1]) : Math.min(cu[j] + .9, Math.max(cu[j] + .2, s0 + gap)), i: j })
        return out
    }
    var tot = 0, wt = []
    for (j = 0; j < n; j++) {
        var m = ws[j].toLowerCase().match(/[aeiouy\u00c0-\u024f]+/g)
        var k = Math.max(1, Math.min(5, m ? m.length : Math.ceil(ws[j].length / 3))) + .35
        if (/[,;:.!?]$/.test(ws[j])) k += .6
        if (j === n - 1) k += .9
        wt.push(k); tot += k
    }
    var nat = tot * .3
    var d = Math.max(.35, gap <= nat * 1.9 ? gap * .96 : nat * 1.25)
    var acc = 0
    for (j = 0; j < n; j++) { out.push({ w: ws[j], s: s0 + d * acc / tot, e: s0 + d * (acc + wt[j]) / tot, i: j }); acc += wt[j] }
    return out
}
