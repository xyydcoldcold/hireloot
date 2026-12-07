import SwiftUI

/// 冒险群岛: a pixel island map of tasks completed per day (like a GitHub contribution graph).
/// Port of islands.js — same tiles, same hash, same layout. Keep the two in sync.
/// One cell per day, one column per week (Sunday on top). Levels: 0 sea / 1 sandbar / 2-3 meadow / 4-5 forest / 6+ treasure.
enum Islands {
    static let n = 12          // pixels per tile side
    static let cell: CGFloat = 24  // points per tile (2pt pixels)
    static let ranges = ["0", "1", "2-3", "4-5", "6+"]
    static var art: GameData.IslandArt { GameData.shared.art.islands }
    static let palette: [Character: Color] = SpriteGrid.palette(GameData.shared.art.islands.pal)

    struct Neighbors { var t = 0, b = 0, l = 0, r = 0, tl = 0, tr = 0, bl = 0, br = 0 }
    struct Cell {
        let date: String
        let num: Int
        let future: Bool
        let today: Bool
        let count: Int
        let lv: Int
        var nb = Neighbors()
        var seed = 0
    }
    struct Layout {
        var cols: [[Cell]]
        var months: [(col: Int, month: Int)]
        var streak: Int
        var biggest: Int
        var total: Int
    }

    /// Same 32-bit hash as islands.js (Math.imul + >>> 0).
    static func hash(_ a: Int, _ b: Int, _ c: Int) -> Int {
        var h = UInt32(truncatingIfNeeded: a) &* 374761393 &+ UInt32(truncatingIfNeeded: b) &* 668265263 &+ UInt32(truncatingIfNeeded: c) &* 1442695041
        h = (h ^ (h >> 13)) &* 1274126177
        return Int(h ^ (h >> 16))
    }
    static func level(_ count: Int) -> Int { art.levels.filter { count >= $0 }.count }

    private static func stamp(_ px: inout [[Character]], _ rows: [String], _ ox: Int, _ oy: Int) {
        for (y, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() where ch != "." {
                let yy = oy + y, xx = ox + x
                if yy >= 0, yy < n, xx >= 0, xx < n { px[yy][xx] = ch }
            }
        }
    }

    /// One tile's pixels. Neighbors outside the map count as sea.
    static func tile(_ lv: Int, _ nb: Neighbors, _ seed: Int) -> [[Character]] {
        func land(_ l: Int) -> Bool { l > 0 }
        var px = Array(repeating: Array(repeating: Character("W"), count: n), count: n)
        if !land(lv) {
            let r = seed % 5
            let waves = [(2 + r % 3, 2), (7, 4 + r % 2), (3, 8), (8 + r % 2, 9)]
            for (x, y) in waves.prefix(2 + seed % 3) { px[y][x] = "w"; px[y][x + 1] = "w"; px[y - 1][x + 2] = "w" }
            for i in 0..<n {
                if land(nb.t) { px[0][i] = "f"; if (i + seed) % 3 == 0 { px[1][i] = "F" } }
                if land(nb.b) { px[n - 1][i] = (i + seed) % 2 == 1 ? "f" : "V" }
                if land(nb.l) { px[i][0] = "f"; if (i + seed) % 3 == 0 { px[i][1] = "F" } }
                if land(nb.r) { px[i][n - 1] = "f"; if (i + seed) % 3 == 1 { px[i][n - 2] = "F" } }
            }
            if land(nb.tl) && !land(nb.t) && !land(nb.l) { px[0][0] = "f" }
            if land(nb.tr) && !land(nb.t) && !land(nb.r) { px[0][n - 1] = "f" }
            if land(nb.bl) && !land(nb.b) && !land(nb.l) { px[n - 1][0] = "f" }
            if land(nb.br) && !land(nb.b) && !land(nb.r) { px[n - 1][n - 1] = "f" }
            return px
        }
        let sandy = lv == 1
        for y in 0..<n {
            for x in 0..<n {
                let v = hash(x, y, seed) % 23
                px[y][x] = sandy ? (v == 0 ? "S" : v == 1 ? "q" : "s") : (v == 0 ? "G" : v == 1 ? "h" : "g")
            }
        }
        let T = !land(nb.t), B = !land(nb.b), L = !land(nb.l), R = !land(nb.r)
        if sandy {
            if T { for i in 0..<n { px[0][i] = "q" } }
            if B { for i in 0..<n { px[n - 2][i] = "S"; px[n - 1][i] = "c" } }
        } else {
            for i in 0..<n {
                if T { px[0][i] = "s"; px[1][i] = "s" }
                if L { px[i][0] = "s"; px[i][1] = "s" }
                if R { px[i][n - 1] = "s"; px[i][n - 2] = "s" }
                if B { px[n - 3][i] = "s"; px[n - 2][i] = "c"; px[n - 1][i] = "C" }
            }
            for i in 0..<n {
                if T && px[2][i] == "g" && i % 3 != 0 { px[2][i] = "h" }
                if B && px[n - 4][i] == "g" { px[n - 4][i] = "h" }
            }
            for i in 0..<n {
                if nb.t == 1 && (i + seed) % 2 == 0 && px[0][i] == "g" { px[0][i] = "s" }
                if nb.b == 1 && (i + seed) % 2 == 1 && px[n - 1][i] != "C" { px[n - 1][i] = "s" }
                if nb.l == 1 && (i + seed) % 2 == 0 { px[i][0] = "s" }
                if nb.r == 1 && (i + seed) % 2 == 1 { px[i][n - 1] = "s" }
            }
        }
        if T && L { px[0][0] = "W"; px[0][1] = "f"; px[1][0] = "f" }
        if T && R { px[0][n - 1] = "W"; px[0][n - 2] = "f"; px[1][n - 1] = "f" }
        if B && L { px[n - 1][0] = "W"; px[n - 2][0] = "W"; px[n - 1][1] = "W" }
        if B && R { px[n - 1][n - 1] = "W"; px[n - 2][n - 1] = "W"; px[n - 1][n - 2] = "W" }
        if !T && !L && !land(nb.tl) { px[0][0] = "W" }
        if !T && !R && !land(nb.tr) { px[0][n - 1] = "W" }
        if !B && !L && !land(nb.bl) { px[n - 1][0] = "C" }
        if !B && !R && !land(nb.br) { px[n - 1][n - 1] = "C" }
        let cy = B ? 0 : 1
        switch lv {
        case 1:
            let x = 3 + seed % 5, y = 3 + (seed >> 3) % 4
            px[y][x] = "Y"; px[y][x + 1] = "S"
            if seed % 3 == 0 { px[y + 3][x - 1] = "p" }
        case 2:
            let a = hash(seed, 1, 0) % 7 + 2, b = hash(seed, 2, 0) % 5 + 3
            px[b][a] = "G"; px[b - 1][a] = "u"; px[b][a + 1] = "G"
            let c = hash(seed, 3, 0) % 6 + 3, d = hash(seed, 4, 0) % 4 + 5
            if seed % 2 == 1 { px[d][c] = "p"; px[d - 1][c] = "x"; px[d][c + 1] = "h" } else { px[d][c] = "y"; px[d][c + 1] = "h" }
        case 3:
            if seed % 4 == 0 { stamp(&px, art.palm, 2 + seed % 2, cy + 1) } else { stamp(&px, art.tree, 1 + seed % 2, cy) }
        default:
            stamp(&px, art.chest, 1, cy + 2)
            px[cy + 1][seed % 2 == 1 ? 9 : 1] = "Y"
        }
        return px
    }

    private static let utc: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "UTC")!
        return c
    }()
    static func dayNum(_ s: String) -> Int {
        let p = s.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, let d = utc.date(from: DateComponents(year: p[0], month: p[1], day: p[2])) else { return 0 }
        return Int((d.timeIntervalSince1970 / 86400).rounded())
    }
    static func fromNum(_ num: Int) -> String {
        let c = utc.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(num) * 86400))
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func layout(counts: [String: Int], today: String, weeks: Int) -> Layout {
        let t = dayNum(today)
        let dow = utc.component(.weekday, from: Date(timeIntervalSince1970: Double(t) * 86400)) - 1
        let start = t - dow - (weeks - 1) * 7
        var cols: [[Cell]] = (0..<weeks).map { c in
            (0..<7).map { r in
                let num = start + c * 7 + r, date = fromNum(num), future = num > t
                let count = future ? 0 : (counts[date] ?? 0)
                return Cell(date: date, num: num, future: future, today: num == t, count: count, lv: future ? 0 : level(count))
            }
        }
        func at(_ c: Int, _ r: Int) -> Int { c >= 0 && c < cols.count && r >= 0 && r < 7 ? cols[c][r].lv : 0 }
        for c in cols.indices {
            for r in 0..<7 {
                cols[c][r].nb = Neighbors(t: at(c, r - 1), b: at(c, r + 1), l: at(c - 1, r), r: at(c + 1, r),
                                          tl: at(c - 1, r - 1), tr: at(c + 1, r - 1), bl: at(c - 1, r + 1), br: at(c + 1, r + 1))
                cols[c][r].seed = hash(cols[c][r].num, 7, 0) % 997
            }
        }
        var months: [(col: Int, month: Int)] = []
        for (c, col) in cols.enumerated() {
            let parts = col[0].date.split(separator: "-").compactMap { Int($0) }
            if parts.count == 3, parts[2] <= 7 { months.append((c, parts[1])) }
        }
        var streak = 0
        var d = (counts[today] ?? 0) > 0 ? t : t - 1
        while (counts[fromNum(d)] ?? 0) > 0 { streak += 1; d -= 1 }
        var biggest = 0
        var seen = Set<Int>()
        for c in cols.indices {
            for r in 0..<7 where cols[c][r].lv > 0 && !seen.contains(c * 7 + r) {
                var size = 0
                var stack = [(c, r)]
                seen.insert(c * 7 + r)
                while let p = stack.popLast() {
                    let (x, y) = p
                    size += 1
                    for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
                        let nx = x + dx, ny = y + dy
                        if at(nx, ny) > 0 && !seen.contains(nx * 7 + ny) { seen.insert(nx * 7 + ny); stack.append((nx, ny)) }
                    }
                }
                biggest = max(biggest, size)
            }
        }
        let total = cols.joined().reduce(0) { $0 + $1.count }
        return Layout(cols: cols, months: months, streak: streak, biggest: biggest, total: total)
    }

    /// Legend: each level is a little 2×2 island that grows from open sea into a treasure island.
    private static let legendShapes = [[[0, 0], [0, 0]], [[1, 0], [0, 0]], [[2, 1], [0, 0]], [[3, 2], [1, 2]], [[3, 4], [2, 3]]]
    static func legendTiles(_ lv: Int) -> [[[Character]]] {
        let s = legendShapes[lv]
        let g = [[0, 0, 0, 0], [0, s[0][0], s[0][1], 0], [0, s[1][0], s[1][1], 0], [0, 0, 0, 0]]
        var out: [[[Character]]] = []
        for r in 1..<3 {
            for c in 1..<3 {
                let nb = Neighbors(t: g[r - 1][c], b: g[r + 1][c], l: g[r][c - 1], r: g[r][c + 1],
                                   tl: g[r - 1][c - 1], tr: g[r - 1][c + 1], bl: g[r + 1][c - 1], br: g[r + 1][c + 1])
                out.append(tile(g[r][c], nb, hash(c, r, lv * 13) % 997))
            }
        }
        return out
    }
}

/// Draws a grid of tiles (columns of rows) in one Canvas.
private struct TileCanvas: View {
    let cols: [[[[Character]]]]  // [column][row] -> pixels
    var dim: Set<Int> = []       // column * 7 + row of tiles drawn darker (days that have not come yet)

    var body: some View {
        let rows = cols.first?.count ?? 0
        Canvas { ctx, _ in
            let px = Islands.cell / CGFloat(Islands.n)
            for (c, col) in cols.enumerated() {
                for (r, tile) in col.enumerated() {
                    let ox = CGFloat(c) * Islands.cell, oy = CGFloat(r) * Islands.cell
                    for (y, line) in tile.enumerated() {
                        for (x, ch) in line.enumerated() {
                            guard let color = Islands.palette[ch] else { continue }
                            ctx.fill(Path(CGRect(x: ox + CGFloat(x) * px, y: oy + CGFloat(y) * px, width: px + 0.02, height: px + 0.02)), with: .color(color))
                        }
                    }
                    if dim.contains(c * 7 + r) {
                        ctx.fill(Path(CGRect(x: ox, y: oy, width: Islands.cell, height: Islands.cell)), with: .color(Theme.edge.opacity(0.6)))
                    }
                }
            }
        }
        .frame(width: CGFloat(cols.count) * Islands.cell, height: CGFloat(rows) * Islands.cell)
        .accessibilityHidden(true)
    }
}

struct IslandMapView: View {
    @EnvironmentObject var store: GameStore
    @State private var width: CGFloat = 0

    private static let flame = SpriteGrid(map: ["...r...", "..rr...", "..ryr..", ".ryyr.r", ".ryyyrr", "ryywyyr", "ryywwyr", ".ryyyr."],
                                          palette: SpriteGrid.palette(["r": "#ff6b3c", "y": "#ffcf4a", "w": "#fff4c2"]))
    private let mapHeight: CGFloat = 21 + 7 * Islands.cell + 6

    var body: some View {
        let l = store.l
        var counts: [String: Int] = [:]
        for t in store.state.tasks { if let d = t.doneDate { counts[d, default: 0] += 1 } }
        // As many weeks as fit (web: same rule on .content width), leaving room for the 今天 tag.
        let narrow = width < 560
        let weeks = max(8, min(53, Int((width - (narrow ? 110 : 140)) / Islands.cell)))
        let m = Islands.layout(counts: counts, today: store.today, weeks: weeks)

        return VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center) { PanelTitle(text: l.t("log.mapTitle")); Spacer(minLength: 10); stats(m, l) }
                VStack(alignment: .leading, spacing: 12) { PanelTitle(text: l.t("log.mapTitle")); stats(m, l) }
            }
            map(m, l).frame(maxWidth: .infinity, minHeight: mapHeight, maxHeight: mapHeight, alignment: .topLeading)
            legend(l)
        }
        .background(GeometryReader { g in Color.clear.onAppear { width = g.size.width }.onChange(of: g.size.width) { width = $0 } })
        .pixelWindow()
    }

    // "完成 <b>12</b> 项": the number in a brighter, larger font.
    private func stat(_ key: String, _ n: Int, _ l: L10n, hot: Bool = false) -> some View {
        let parts = l.t(key).components(separatedBy: "{n}")
        var text = Text(parts.first ?? "").font(Theme.font(Theme.s)).foregroundColor(Theme.muted)
        text = text + Text("\(n)").font(Theme.font(narrowStats ? Theme.s : Theme.m)).foregroundColor(hot ? Theme.gold : Theme.ink)
        if parts.count > 1 { text = text + Text(parts[1]).font(Theme.font(Theme.s)).foregroundColor(Theme.muted) }
        return HStack(spacing: 6) {
            if hot { PixelSprite(grid: Self.flame, px: 2) }
            text.lineLimit(1)
        }
        .padding(.horizontal, narrowStats ? 8 : 12).padding(.vertical, narrowStats ? 4 : 6)
        .background(Theme.deep)
        .overlay(Rectangle().strokeBorder(Theme.edge, lineWidth: 3))
    }
    private var narrowStats: Bool { width > 0 && width < 560 }

    private func stats(_ m: Islands.Layout, _ l: L10n) -> some View {
        HStack(spacing: 8) {
            stat("log.mapDone", m.total, l)
            stat("log.mapStreak", m.streak, l, hot: true)
            stat("log.mapIsland", m.biggest, l)
        }
        .fixedSize()
    }

    private func map(_ m: Islands.Layout, _ l: L10n) -> some View {
        let days = l.list("log.mapDays"), months = l.list("log.mapMonths")
        let tiles = m.cols.map { $0.map { Islands.tile($0.lv, $0.nb, $0.seed) } }
        var dim = Set<Int>()
        var todayAt = (col: 0, row: 0)
        for (c, col) in m.cols.enumerated() {
            for (r, cell) in col.enumerated() {
                if cell.future { dim.insert(c * 7 + r) }
                if cell.today { todayAt = (c, r) }
            }
        }
        return HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(width: 0, height: 24)  // width 0: Color.clear would otherwise grow and push the map right
                ForEach(0..<7, id: \.self) { i in
                    Text(i < days.count ? days[i] : "").font(Theme.font(Theme.s)).foregroundStyle(Theme.muted)
                        .frame(height: Islands.cell)
                }
            }
            VStack(alignment: .leading, spacing: 3) {
                ZStack(alignment: .topLeading) {
                    ForEach(m.months.indices, id: \.self) { i in
                        let mo = m.months[i]
                        Text(mo.month - 1 < months.count ? months[mo.month - 1] : "").font(Theme.font(Theme.s)).foregroundStyle(Theme.muted)
                            .fixedSize().offset(x: CGFloat(mo.col) * Islands.cell)
                    }
                }
                .frame(height: 18, alignment: .topLeading)
                ZStack(alignment: .topLeading) {
                    TileCanvas(cols: tiles, dim: dim)
                        .padding(3).background(Theme.edge)
                        .padding(2).background(Color(hex: "#3a4190"))
                        .background(Rectangle().fill(Color.black.opacity(0.45)).offset(x: 4, y: 4))
                    TodayMarker()
                        .offset(x: 5 + CGFloat(todayAt.col) * Islands.cell - 6, y: 5 + CGFloat(todayAt.row) * Islands.cell - 6)
                    TodayTag(text: l.t("log.mapToday"))
                        .offset(x: CGFloat(todayAt.col + 1) * Islands.cell + 18, y: CGFloat(todayAt.row) * Islands.cell + 3)
                }
            }
        }
    }

    private func legend(_ l: L10n) -> some View {
        let names = l.list("log.mapLevels")
        func step(_ lv: Int) -> some View {
            let t = Islands.legendTiles(lv)
            return HStack(spacing: 10) {
                TileCanvas(cols: [[t[0], t[2]], [t[1], t[3]]])
                    .padding(2).background(Theme.edge)
                VStack(alignment: .leading, spacing: 2) {
                    Text(lv < names.count ? names[lv] : "").font(Theme.font(Theme.s)).foregroundStyle(Theme.ink)
                    Text(Islands.ranges[lv]).font(Theme.font(Theme.s)).foregroundStyle(Theme.muted)
                }
                .fixedSize()
            }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                ForEach(0..<5, id: \.self) { lv in
                    if lv > 0 { Spacer(minLength: 4); Text("▶").font(Theme.font(10)).foregroundStyle(Theme.gold); Spacer(minLength: 4) }
                    step(lv)
                }
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 16, alignment: .leading)], alignment: .leading, spacing: 12) {
                ForEach(0..<5, id: \.self) { step($0) }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.deep)
        .overlay(Rectangle().strokeBorder(Theme.edge, lineWidth: 3))
    }
}

/// Blinking gold frame around today's tile (hard on/off steps like the web's steps(2) animation).
private struct TodayMarker: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { ctx in
            let on = Int(ctx.date.timeIntervalSinceReferenceDate * 2) % 2 == 0
            ZStack {
                Rectangle().strokeBorder(Theme.edge, lineWidth: 2).frame(width: 36, height: 36)
                Rectangle().strokeBorder(on ? Theme.gold : Color(hex: "#fff4c2"), lineWidth: 4).frame(width: 32, height: 32)
                Rectangle().strokeBorder(Theme.edge, lineWidth: 2).frame(width: 24, height: 24)
            }
        }
        .frame(width: 36, height: 36)
        .allowsHitTesting(false)
    }
}

/// Gold "今天 ◀" label pointing at today's tile.
private struct TodayTag: View {
    let text: String
    var body: some View {
        HStack(spacing: 0) {
            Path { p in p.move(to: CGPoint(x: 8, y: 0)); p.addLine(to: CGPoint(x: 0, y: 6)); p.addLine(to: CGPoint(x: 8, y: 12)); p.closeSubpath() }
                .fill(Theme.gold).frame(width: 8, height: 12).offset(x: 0)
            Text(text).font(Theme.font(Theme.s)).foregroundStyle(Theme.edge).fixedSize()
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(Theme.gold)
                .overlay(Rectangle().strokeBorder(Theme.edge, lineWidth: 2))
                .background(Rectangle().fill(Color.black.opacity(0.45)).offset(x: 2, y: 2))
        }
        .offset(x: -8)
        .allowsHitTesting(false)
    }
}
