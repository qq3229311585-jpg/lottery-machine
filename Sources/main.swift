// 摇奖机 —— 风格取自「我的 UI 元件库」记账 App 那一套:
// 浅灰底 + 白卡片 + 墨色胶囊按钮(呼吸阴影)+ 流光文字 + 跳点 + 绿色对勾弹跳,跟随系统深浅色。
import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - 颜色 token(亮/暗两套,和元件库 .bk / .bk-dark 一致)

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
                  green: CGFloat((hex >> 8) & 0xff) / 255,
                  blue: CGFloat(hex & 0xff) / 255, alpha: alpha)
    }
}

func dyn(_ light: NSColor, _ dark: NSColor) -> Color {
    Color(nsColor: NSColor(name: nil) { ap in
        ap.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
    })
}

enum T {
    static let bg      = dyn(NSColor(hex: 0xf5f5f7), NSColor(hex: 0x101113))
    static let surface = dyn(NSColor(hex: 0xffffff), NSColor(hex: 0x1c1c1e))
    static let t1      = dyn(NSColor(hex: 0x1d1d1f), NSColor(hex: 0xf5f5f7))
    static let t2      = dyn(NSColor(hex: 0x6e6e73), NSColor(hex: 0xaeaeb2))
    static let t3      = dyn(NSColor(hex: 0xaeaeb2), NSColor(hex: 0x8e8e93))
    static let t4      = dyn(NSColor(hex: 0xc8c8cc), NSColor(hex: 0x5a5a5e))
    static let hair    = dyn(NSColor(white: 0, alpha: 0.05), NSColor(white: 1, alpha: 0.10))
    static let field   = dyn(NSColor(white: 0, alpha: 0.035), NSColor(white: 1, alpha: 0.06))
    static let acc     = dyn(NSColor(hex: 0x1c1c1e), NSColor(hex: 0xf5f5f7))
    static let accInk  = dyn(NSColor(hex: 0xffffff), NSColor(hex: 0x1c1c1e))
    static let income  = Color(nsColor: NSColor(hex: 0x43a568))
    static let danger  = Color(nsColor: NSColor(hex: 0xd46a6a))
    // 分类色(记账 palette.ts 那一组,饱和度都压得很低)
    static let cats: [Color] = [0xd38546, 0x5b82d6, 0x43a568, 0xc8a66a, 0xd46a6a, 0x8a6fd1, 0x2e7d6e, 0xb9752f]
        .map { Color(nsColor: NSColor(hex: $0)) }

    // 0~7 用调色板;8 以后自动生成:在「色相 × 深/中/浅」里,每次挑离已有颜色(调色板 + 之前生成的)最远的那个,
    // 饱和度和调色板一样低调
    static let paletteHB: [(Double, Double)] = ([0xd38546, 0x5b82d6, 0x43a568, 0xc8a66a, 0xd46a6a, 0x8a6fd1, 0x2e7d6e, 0xb9752f] as [UInt32]).map {
        var h: CGFloat = 0, b: CGFloat = 0
        NSColor(hex: $0).usingColorSpace(.sRGB)!.getHue(&h, saturation: nil, brightness: &b, alpha: nil)
        return (Double(h), Double(b))
    }
    static let generatedHB: [(Double, Double)] = {
        func dist(_ a: (Double, Double), _ b: (Double, Double)) -> Double {
            let dh = min(abs(a.0 - b.0), 1 - abs(a.0 - b.0))
            return (dh * dh + 0.25 * (a.1 - b.1) * (a.1 - b.1)).squareRoot()
        }
        var taken = paletteHB, out: [(Double, Double)] = []
        for _ in 0..<48 {
            var best = (0.0, 0.72), bestD = -1.0
            for step in stride(from: 0, to: 360, by: 2) {
                for v in [0.55, 0.72, 0.88] {
                    let c = (Double(step) / 360, v)
                    let d = taken.map { dist($0, c) }.min()!
                    if d > bestD { bestD = d; best = c }
                }
            }
            taken.append(best); out.append(best)
        }
        return out
    }()
    static func color(_ i: Int) -> Color {
        if i < cats.count { return cats[i] }
        let (h, v) = generatedHB[(i - cats.count) % generatedHB.count]
        return Color(hue: h, saturation: 0.45, brightness: v)
    }
}

// MARK: - 主题:白卡片(v1)/ 液态玻璃

private struct GlassThemeKey: EnvironmentKey { static let defaultValue = false }
extension EnvironmentValues {
    var glassTheme: Bool {
        get { self[GlassThemeKey.self] }
        set { self[GlassThemeKey.self] = newValue }
    }
}

/// 卡片底:v1 = 白卡片 + 柔和阴影;玻璃主题 = 系统液态玻璃
struct CardBG<S: Shape>: ViewModifier {
    let shape: S
    var shadow: (CGFloat, CGFloat, Double) = (16, 6, 0.05)   // radius, y, opacity
    @Environment(\.glassTheme) private var glass
    func body(content: Content) -> some View {
        if glass, #available(macOS 26.0, *) {
            content.glassEffect(.regular, in: shape)
        } else {
            content.background(shape.fill(T.surface).shadow(color: .black.opacity(shadow.2), radius: shadow.0, y: shadow.1))
        }
    }
}

/// 玻璃主题的背景:当前方案的颜色化成几团很糊的光斑,慢慢漂,让玻璃有东西可以折射
struct GlassBackdrop: View {
    let colors: [Color]
    var body: some View {
        GeometryReader { g in
            TimelineView(.animation(minimumInterval: 1.0 / 30)) { ctx in
                let t = ctx.date.timeIntervalSinceReferenceDate
                let w = g.size.width, h = g.size.height
                ZStack {
                    T.bg
                    ZStack {
                        ForEach(Array(colors.prefix(4).enumerated()), id: \.offset) { i, c in
                            let fi = Double(i)
                            Circle()
                                .fill(c.opacity(0.55))
                                .frame(width: w * 0.45, height: w * 0.45)
                                .position(x: w * (0.12 + 0.26 * fi + 0.06 * sin(t * 0.13 + fi * 1.7)),
                                          y: h * (0.4 + 0.3 * sin(fi * 2.1) + 0.08 * cos(t * 0.11 + fi)))
                        }
                    }
                    .blur(radius: 90)
                }
            }
        }
        .animation(.easeInOut(duration: 1.2), value: colors.count)
    }
}

// MARK: - 数据

struct Option: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var weight: Double
    var colorIndex: Int
    var price: String? = nil      // 价格原样存字符串:10 / 12-13 / 9.7 都行,空 = 不显示
    var category: String? = nil   // 分类,暂时只存不显示(留给以后的首页)
    var initial: Double? = nil    // 奖池模式:一开始放了几个(weight = 还剩几个)
    var pinned: Bool? = nil       // 用拨轮拨过 = 钉住,别的怎么拨它都不动
    var color: Color { T.color(colorIndex) }
    var priceText: String? {
        guard let p = price?.trimmingCharacters(in: .whitespaces), !p.isEmpty else { return nil }
        return "¥" + p
    }
    var valid: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && weight > 0 }
}

struct Plan: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var options: [Option]
    var kind: String? = nil                    // nil = 概率;"pool" = 奖池(抽一次少一个)
    var weightMode: String? = nil              // equal / random / custom;没有就按数字推断
    var customWeights: [String: Double]? = nil // 自定义时手填的那套数字,切走再切回来能恢复
    var colors: [Color] { options.filter(\.valid).map(\.color) }
}

enum WeightMode: String, CaseIterable {
    case equal, random, custom
    var title: String { ["equal": "平均分配", "random": "随机分配", "custom": "自定义"][rawValue]! }
    var icon: String { ["equal": "equal", "random": "shuffle", "custom": "slider.horizontal.3"][rawValue]! }
}

final class Store: ObservableObject {
    @Published var plans: [Plan] { didSet { save() } }
    @Published var currentID: UUID?
    @Published var lastUsedID: UUID? {
        didSet { UserDefaults.standard.set(lastUsedID?.uuidString, forKey: "lastPlan") }
    }
    @Published var history: [Option] = []

    private var ci: Int? { plans.firstIndex { $0.id == currentID } }
    var current: Plan? { ci.map { plans[$0] } }
    /// 当前方案的选项(摇奖页用的都是它)
    var options: [Option] {
        get { ci.map { plans[$0].options } ?? [] }
        set { if let i = ci { plans[i].options = newValue } }
    }

    init() {
        let ud = UserDefaults.standard
        if let d = ud.data(forKey: "plans.v1"), let p = try? JSONDecoder().decode([Plan].self, from: d) {
            plans = p
        } else if let d = ud.data(forKey: "options.v1"),
                  let o = try? JSONDecoder().decode([Option].self, from: d), !o.isEmpty {
            // 旧版只有一组选项:迁移成第一个方案
            let food = o.contains { $0.category != nil || $0.price != nil }
            plans = [Plan(name: food ? "今天吃什么" : "我的方案", options: o)]
        } else {
            plans = [Plan(name: "抽奖", options: [
                Option(name: "一等奖", weight: 5, colorIndex: 0),
                Option(name: "二等奖", weight: 15, colorIndex: 1),
                Option(name: "三等奖", weight: 30, colorIndex: 2),
                Option(name: "谢谢参与", weight: 50, colorIndex: 3),
            ])]
        }
        // 启动时清掉上次留下的空选项
        plans = plans.map { var p = $0; p.options = p.options.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }; return p }
        if let s = ud.string(forKey: "lastPlan"), let id = UUID(uuidString: s), plans.contains(where: { $0.id == id }) {
            lastUsedID = id
        } else {
            lastUsedID = plans.first?.id
        }
        save()
    }

    private func save() {
        if let d = try? JSONEncoder().encode(plans) { UserDefaults.standard.set(d, forKey: "plans.v1") }
    }

    // —— 方案 ——
    func plan(_ id: UUID?) -> Plan? { plans.first { $0.id == id } }

    /// 清掉当前方案里没写名字的选项(加了又没填就走掉的那种)
    func pruneEmpty() {
        guard let i = plans.firstIndex(where: { $0.id == currentID }) else { return }
        let kept = plans[i].options.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        if kept.count != plans[i].options.count { plans[i].options = kept }
    }

    func open(_ id: UUID) {
        pruneEmpty()
        currentID = id
        lastUsedID = id
        history = []
    }

    @discardableResult
    func newPlan(name: String = "新方案", pool: Bool = false) -> UUID {
        var p = Plan(name: name, options: [])
        if pool { p.kind = "pool" }
        plans.append(p)
        return p.id
    }

    func duplicate(_ id: UUID) {
        guard let i = plans.firstIndex(where: { $0.id == id }) else { return }
        var p = plans[i]
        p.id = UUID(); p.name += " 副本"
        p.options = p.options.map { var o = $0; o.id = UUID(); return o }
        plans.insert(p, at: i + 1)
    }

    func delete(_ id: UUID) {
        plans.removeAll { $0.id == id }
        if lastUsedID == id { lastUsedID = plans.first?.id }
        if currentID == id { currentID = nil }
    }

    func rename(_ id: UUID, _ name: String) {
        guard let i = plans.firstIndex(where: { $0.id == id }) else { return }
        let n = name.trimmingCharacters(in: .whitespaces)
        plans[i].name = n.isEmpty ? "未命名" : n
    }

    /// 导入 JSON。标准格式见仓库 docs/导入格式.md:
    /// {"format":"lottery-machine","version":1,"name":"今天吃什么","type":"probability"|"pool",
    ///  "options":[{"name":"炒饭","weight":10,"count":3,"price":10,"category":"面和饭"}]}
    /// 另外兼容三种简写:[{...}] / ["选项A","选项B"] / {"分类":["选项",...]}
    @discardableResult
    func importJSON(_ url: URL) -> Bool {
        guard let d = try? Data(contentsOf: url), let j = try? JSONSerialization.jsonObject(with: d) else { return false }
        func str(_ v: Any?) -> String? {
            switch v {
            case let s as String:
                let t = s.trimmingCharacters(in: .whitespaces)
                return t.isEmpty ? nil : t
            case let n as NSNumber:
                let x = n.doubleValue
                return x == x.rounded() ? String(Int(x)) : String(x)
            default: return nil
            }
        }
        func num(_ v: Any?) -> Double? {
            if let n = v as? NSNumber { return n.doubleValue }
            if let s = v as? String { return Double(s.trimmingCharacters(in: .whitespaces)) }
            return nil
        }
        var planName = url.deletingPathExtension().lastPathComponent
        var pool = false
        // (名字, 价格, 分类, 权重或个数, 是否写了权重)
        var items: [(String, String?, String?, Double?)] = []
        func take(_ v: Any, cat: String?) {
            if let s = str(v) { items.append((s, nil, cat, nil)); return }
            guard let o = v as? [String: Any], let n = str(o["name"] ?? o["title"]) else { return }
            let w = pool ? num(o["count"] ?? o["weight"]) : num(o["weight"] ?? o["count"])
            items.append((n, str(o["price"]), str(o["category"]) ?? cat, w))
        }
        if let obj = j as? [String: Any], let opts = obj["options"] as? [Any] {
            // 标准格式
            if let n = str(obj["name"]) { planName = n }
            pool = (str(obj["type"]) ?? "").lowercased() == "pool"
            opts.forEach { take($0, cat: nil) }
        } else if let arr = j as? [Any] {
            arr.forEach { take($0, cat: nil) }
        } else if let dict = j as? [String: Any] {
            for (k, v) in dict { (v as? [Any])?.forEach { take($0, cat: k) } }
        }
        guard !items.isEmpty else { return false }
        let opts = items.enumerated().map { i, x -> Option in
            if pool {
                let c = max(0, (x.3 ?? 1).rounded())
                return Option(name: x.0, weight: c, colorIndex: i, price: x.1, category: x.2, initial: c)
            }
            return Option(name: x.0, weight: max(0, x.3 ?? 10), colorIndex: i, price: x.1, category: x.2)
        }
        var p = Plan(name: planName, options: opts)
        if pool { p.kind = "pool" }
        else {
            // 没写权重或全一样 = 平均分配;写了不一样的 = 自定义
            p.weightMode = Set(opts.map(\.weight)).count <= 1 ? WeightMode.equal.rawValue : WeightMode.custom.rawValue
        }
        plans.append(p)
        return true
    }

    /// 导出成标准格式
    func exportJSON(_ id: UUID, to url: URL) {
        guard let p = plan(id) else { return }
        let pool = p.kind == "pool"
        func priceValue(_ s: String?) -> Any? {
            guard let s else { return nil }
            if let x = Double(s) { return x == x.rounded() ? Int(x) as Any : x as Any }
            return s
        }
        let opts: [[String: Any]] = p.options
            .filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
            .map { o in
                var d: [String: Any] = ["name": o.name]
                let n = pool ? (o.initial ?? o.weight) : o.weight
                d[pool ? "count" : "weight"] = n == n.rounded() ? Int(n) as Any : n as Any
                if let pr = priceValue(o.price) { d["price"] = pr }
                if let c = o.category { d["category"] = c }
                return d
            }
        let root: [String: Any] = [
            "format": "lottery-machine", "version": 1,
            "name": p.name, "type": pool ? "pool" : "probability",
            "options": opts,
        ]
        if let data = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]) {
            try? data.write(to: url)
        }
    }

    // —— 当前方案里的选项 ——
    var valid: [Option] { options.filter(\.valid) }
    var total: Double { valid.reduce(0) { $0 + $1.weight } }

    func percent(_ o: Option) -> Double {
        guard o.valid, total > 0 else { return 0 }
        return o.weight / total * 100
    }

    // —— 奖池 ——
    var isPool: Bool { current?.kind == "pool" }
    /// 转轴上显示的:概率模式只显示能抽的;奖池模式抽完的也留着(变淡),转轴不会因为少了一项而跳
    var reelItems: [Option] {
        isPool ? options.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty } : valid
    }
    var poolLeft: Int { Int(valid.reduce(0) { $0 + $1.weight }) }
    func consume(_ id: UUID) {
        guard isPool, let i = options.firstIndex(where: { $0.id == id }) else { return }
        options[i].weight = max(0, options[i].weight - 1)
    }
    func refill() {
        guard isPool else { return }
        options = options.map { var o = $0; o.weight = o.initial ?? o.weight; return o }
    }

    func draw() -> Option? {
        let v = valid
        guard !v.isEmpty else { return nil }
        var r = Double.random(in: 0..<total)
        for o in v {
            if r < o.weight { return o }
            r -= o.weight
        }
        return v.last
    }

    @discardableResult
    func add() -> UUID {
        let used = Set(options.map(\.colorIndex))
        let ci = (0...).first { !used.contains($0) }!
        let o = isPool ? Option(name: "", weight: 1, colorIndex: ci, initial: 1)
                       : Option(name: "", weight: 10, colorIndex: ci)
        options.append(o)
        return o.id
    }

    /// 点圆点换色:按顺序换到下一个没被别的选项占用的颜色;调色板 8 色都被占了就换一个新生成的
    func cycleColor(_ id: UUID) {
        guard let i = options.firstIndex(where: { $0.id == id }) else { return }
        let others = Set(options.filter { $0.id != id }.map(\.colorIndex))
        let free = (0..<T.cats.count).filter { !others.contains($0) }
        let cur = options[i].colorIndex
        if let next = free.first(where: { $0 > cur }) ?? free.first, next != cur {
            options[i].colorIndex = next
        } else {
            // 调色板全被占:往后走到下一个没被占的生成色,走到头再从头找
            let lo = T.cats.count, hi = T.cats.count + T.generatedHB.count
            options[i].colorIndex = (max(cur + 1, lo)..<hi).first { !others.contains($0) }
                ?? (lo..<hi).first { !others.contains($0) } ?? cur
        }
    }

    func equalize() {
        for i in options.indices { options[i].weight = 10 }
    }

    // —— 概率模式 ——
    var mode: WeightMode {
        if let r = current?.weightMode, let m = WeightMode(rawValue: r) { return m }
        let w = Set(valid.map(\.weight))
        return w.count <= 1 ? .equal : .custom
    }

    // —— 拨过就钉住 ——
    private func named(_ p: Plan) -> [Int] {
        p.options.indices.filter { !p.options[$0].name.trimmingCharacters(in: .whitespaces).isEmpty }
    }
    /// 没钉住的选项平分剩下的百分比(按它们原来的比例分)
    private func shareRest(_ p: inout Plan) {
        let ids = named(p)
        let free = ids.filter { p.options[$0].pinned != true }
        guard !free.isEmpty, ids.contains(where: { p.options[$0].pinned == true }) else { return }
        let pinnedSum = ids.filter { p.options[$0].pinned == true }.reduce(0) { $0 + p.options[$1].weight }
        let rest = max(0, 100 - pinnedSum)
        let cur = free.reduce(0) { $0 + max(0, p.options[$1].weight) }
        for j in free {
            let w = cur > 0 ? rest * max(0, p.options[j].weight) / cur : rest / Double(free.count)
            p.options[j].weight = (w * 100).rounded() / 100
        }
    }
    /// 拨轮拨到 n%:钉住这一项,其余没钉的自动补齐到 100%
    func setPercent(_ id: UUID, _ n: Double) {
        guard let i = plans.firstIndex(where: { $0.id == currentID }) else { return }
        var p = plans[i]
        let ids = named(p)
        // 第一次钉:先把所有数字换算成百分比(合计 100),之后数字就是百分比本身
        if !p.options.contains(where: { $0.pinned == true }) {
            let tot = ids.reduce(0) { $0 + max(0, p.options[$1].weight) }
            if tot > 0 { for j in ids { p.options[j].weight = (p.options[j].weight / tot * 10000).rounded() / 100 } }
        }
        guard let k = p.options.firstIndex(where: { $0.id == id }) else { return }
        p.options[k].weight = n
        for j in ids where p.options[j].pinned == nil { p.options[j].pinned = false }
        p.options[k].pinned = true
        shareRest(&p)
        p.weightMode = WeightMode.custom.rawValue
        p.customWeights = Dictionary(uniqueKeysWithValues: p.options.map { ($0.id.uuidString, $0.weight) })
        plans[i] = p
    }
    /// 选项增删后,没钉的重新补齐
    func reshareAfterAdd(_ id: UUID) {
        guard let i = plans.firstIndex(where: { $0.id == currentID }),
              plans[i].options.contains(where: { $0.pinned == true }),
              let k = plans[i].options.firstIndex(where: { $0.id == id }) else { return }
        plans[i].options[k].pinned = false
    }
    func reshare() {
        guard let i = plans.firstIndex(where: { $0.id == currentID }) else { return }
        var p = plans[i]; shareRest(&p); plans[i] = p
    }
    /// 别的已钉住的加起来多少(拨轮上限 = 100 - 这个数)
    func pinnedOthers(_ id: UUID) -> Double {
        valid.filter { $0.pinned == true && $0.id != id }.reduce(0) { $0 + $1.weight }
    }
    /// 全都钉住了但合计不是 100:返回合计,用来在标题旁提醒
    var pinnedTotalWarning: Double? {
        let n = options.filter { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
        guard !isPool, !n.isEmpty, n.allSatisfy({ $0.pinned == true }) else { return nil }
        let t = n.reduce(0) { $0 + $1.weight }
        return abs(t - 100) < 0.5 ? nil : t
    }

    func setMode(_ m: WeightMode) {
        guard let i = plans.firstIndex(where: { $0.id == currentID }) else { return }
        var p = plans[i]
        // 离开自定义前,先把当前手填的数字存起来
        if mode == .custom, p.customWeights == nil {
            p.customWeights = Dictionary(uniqueKeysWithValues: p.options.map { ($0.id.uuidString, $0.weight) })
        }
        if m != .custom { for j in p.options.indices { p.options[j].pinned = nil } }
        switch m {
        case .equal:
            for j in p.options.indices { p.options[j].weight = 10 }
        case .random:
            // 把 100 随机切成 n 份,每份至少 1(选项超过 100 个时退化成 1~10 随机)
            let idx = p.options.indices.filter { !p.options[$0].name.trimmingCharacters(in: .whitespaces).isEmpty }
            let n = idx.count
            if n > 0 && n <= 100 {
                let cuts = Array(1..<100).shuffled().prefix(n - 1).sorted()
                let parts = zip([0] + cuts, cuts + [100]).map { Double($1 - $0) }
                for (j, w) in zip(idx, parts) { p.options[j].weight = w }
            } else {
                for j in idx { p.options[j].weight = Double(Int.random(in: 1...10)) }
            }
        case .custom:
            if let cw = p.customWeights {
                for j in p.options.indices { p.options[j].weight = cw[p.options[j].id.uuidString] ?? 10 }
            }
        }
        p.weightMode = m.rawValue
        plans[i] = p
    }

    /// 手动改了某个数字:变成自定义,并记下这一套
    func markCustom() {
        guard let i = plans.firstIndex(where: { $0.id == currentID }) else { return }
        plans[i].weightMode = WeightMode.custom.rawValue
        plans[i].customWeights = Dictionary(uniqueKeysWithValues: plans[i].options.map { ($0.id.uuidString, $0.weight) })
    }
}

func fmtPct(_ p: Double) -> String {
    if p == 0 { return "0%" }
    if p < 0.1 { return "<0.1%" }
    let s = String(format: "%.1f", p)
    return (s.hasSuffix(".0") ? String(s.dropLast(2)) : s) + "%"
}

// MARK: - 小元件:流光文字 / 跳点 / 对勾

struct Shimmer: View {
    let text: String
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            let p = t.truncatingRemainder(dividingBy: 1.8) / 1.8
            let c = 1.5 - p * 2.0
            Text(text)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(LinearGradient(stops: [
                    .init(color: T.t2, location: 0), .init(color: T.t2, location: 0.2),
                    .init(color: T.t1, location: 0.38), .init(color: T.acc, location: 0.5),
                    .init(color: T.t1, location: 0.62), .init(color: T.t2, location: 0.8),
                    .init(color: T.t2, location: 1),
                ], startPoint: UnitPoint(x: c - 0.9, y: 0.5), endPoint: UnitPoint(x: c + 0.9, y: 0.5)))
        }
    }
}

struct JumpDots: View {
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(spacing: 1) {
                ForEach(0..<3) { i in
                    let ph = (t - Double(i) * 0.18).truncatingRemainder(dividingBy: 1.2) / 1.2
                    let up = ph < 0.6 ? sin(ph / 0.6 * .pi) : 0
                    Text(".").font(.system(size: 15, weight: .medium))
                        .foregroundStyle(T.t2)
                        .opacity(0.4 + 0.6 * up)
                        .offset(y: -3 * up)
                }
            }
        }
    }
}


// MARK: - 胶囊按钮(呼吸阴影)

struct PillButtonStyle: ButtonStyle {
    var breathing: Bool
    var k: CGFloat = 1
    func makeBody(configuration: Configuration) -> some View {
        PillBody(configuration: configuration, k: k)
    }
}

struct PillBody: View {
    let configuration: ButtonStyle.Configuration
    let k: CGFloat
    @Environment(\.glassTheme) private var glass
    var body: some View {
        let label = configuration.label
            .font(.system(size: 15 * k, weight: .medium))
            .foregroundStyle(T.accInk)
            .frame(width: 188 * k, height: 54 * k)
        Group {
            if glass, #available(macOS 26.0, *) {
                // 墨色染过的玻璃:还是那颗黑胶囊,但边缘透光、按下会流动
                label.glassEffect(.regular.tint(T.acc).interactive(), in: Capsule())
                    .background(Capsule().fill(T.acc).padding(1))   // 垫一层实墨色,不让底色透成灰
            } else {
                label.background(Capsule().fill(T.acc))
                    .shadow(color: .black.opacity(0.12), radius: 6, y: 3)
            }
        }
        .scaleEffect(configuration.isPressed ? 0.96 : 1)
        .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

// MARK: - 转轴运动:手拖 / 触控板 / 滚轮 + 惯性(先快后慢)+ 吸附到格 + 摇奖补间

final class ReelMotion: ObservableObject {
    /// 以「行」为单位的位置;中间那格 = round(pos)。转轴首尾相接,pos 可以无限增减
    @Published var pos: Double = 0
    /// 正在被按住(卡片会微微下沉)
    @Published var grabbing = false
    /// 手指「想要」的位置;实际 pos 带着棘轮感、稍慢一拍去追它
    private var raw: Double = 0

    private enum Mode {
        case idle, drag
        case coast(v: Double, k: Double, target: Double)      // 惯性滑行,指数减速,预先算好落点
        case snap(target: Double)                             // 临界阻尼弹簧吸附到整格
        case tween(from: Double, to: Double, start: CFTimeInterval, dur: Double, inOut: Bool)  // 摇奖 / 倒带
    }
    private var mode: Mode = .idle
    private var vel: Double = 0
    private var timer: Timer?
    private var lastTick: CFTimeInterval = 0
    private var trackV: Double = 0
    private var lastMoveT: CFTimeInterval = 0
    private var lastRow = 0
    private var onFinish: (() -> Void)?

    var isSpinning: Bool { if case .tween = mode { return true }; return false }

    // —— 手动 ——
    func beginDrag() {
        guard !isSpinning else { return }
        mode = .drag; trackV = 0; lastMoveT = CACurrentMediaTime()
        raw = pos                                   // 接住正在滑的转轴,保留当前速度,不会突然顿住
        grabbing = true
        run()
    }
    func drag(byRows d: Double) {
        guard !isSpinning else { return }
        if case .drag = mode {} else { beginDrag() }
        let now = CACurrentMediaTime()
        let dt = max(now - lastMoveT, 1.0 / 240)
        lastMoveT = now
        raw += d * 0.85                              // 稍微「重」一点:手指走 1,转轴走 0.85
        trackV = 0.6 * (d * 0.85 / dt) + 0.4 * trackV
    }
    func endDrag() {
        guard case .drag = mode else { return }
        grabbing = false
        // 手停住超过 80ms 再松开 = 不甩
        fling(CACurrentMediaTime() - lastMoveT > 0.08 ? 0 : trackV)
    }
    /// 滚轮一格 = 一行
    func wheelStep(_ dir: Int) {
        guard !isSpinning else { return }
        var base = pos.rounded()
        if case .snap(let t) = mode { base = t }
        mode = .snap(target: base + Double(dir))
        run()
    }

    private func fling(_ v0: Double) {
        let v = max(-30, min(30, v0))
        let k0 = 4.2                                   // 摩擦:越大停得越快
        let target = (pos + v / k0).rounded()          // 按惯性预测落点,取整格
        let dist = target - pos
        if abs(v) < 1 || dist == 0 || dist.sign != v.sign {
            vel = v * 0.3; mode = .snap(target: target)
        } else {
            mode = .coast(v: v, k: v / dist, target: target)   // 微调摩擦,让它正好滑到整格
        }
        run()
    }

    // —— 摇奖 ——
    func spin(to target: Double, duration: Double, inOut: Bool = false, done: @escaping () -> Void) {
        grabbing = false
        mode = .tween(from: pos, to: target, start: CACurrentMediaTime(), dur: duration, inOut: inOut)
        onFinish = done
        run()
    }

    // —— 帧循环 ——
    private func run() {
        lastTick = CACurrentMediaTime()
        guard timer == nil else { return }
        let t = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] _ in self?.tick() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }
    private func stop() { timer?.invalidate(); timer = nil }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = min(now - lastTick, 1.0 / 30)
        lastTick = now
        switch mode {
        case .idle: stop()
        case .drag:
            // 棘轮:靠近整格时「黏」一下,过了一半再翻过去;然后 pos 用弹簧追,带一点拖后的分量感
            let f = floor(raw), t = raw - f
            let detented = f + t - 0.72 * sin(2 * .pi * t) / (2 * .pi)
            let w = 20.0
            for _ in 0..<4 {
                let h = dt / 4
                vel += (-w * w * (pos - detented) - 2 * w * vel) * h
                pos += vel * h
            }
            haptic()
        case .coast(var v, let k, let target):
            pos += v * dt
            v *= exp(-k * dt)
            if abs(v) < 0.6 || (target - pos) * (v < 0 ? -1 : 1) <= 0.02 { vel = v; mode = .snap(target: target) }
            else { mode = .coast(v: v, k: k, target: target) }
            haptic()
        case .snap(let target):
            let w = 15.0
            for _ in 0..<4 {                            // 小步积分,稳定
                let h = dt / 4
                vel += (-w * w * (pos - target) - 2 * w * vel) * h
                pos += vel * h
            }
            if abs(pos - target) < 0.0005 && abs(vel) < 0.01 { pos = target; vel = 0; mode = .idle }
            haptic()
        case .tween(let from, let to, let start, let dur, let inOut):
            let u = min(1, (now - start) / dur)
            let e = inOut
                ? (u < 0.5 ? 4 * u * u * u : 1 - pow(-2 * u + 2, 3) / 2)   // 倒带:慢起、加速、慢停
                : 1 - pow(1 - u, 3.2)                                   // 摇奖:先快后慢
            pos = from + (to - from) * e
            if u >= 1 {
                pos = to; mode = .idle
                let f = onFinish; onFinish = nil; f?()
            }
        }
    }

    private func haptic() {
        let r = Int(pos.rounded())
        if r != lastRow {
            lastRow = r
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
        }
    }
}

/// 接住鼠标拖动、触控板双指滑、鼠标滚轮
struct ReelInput: NSViewRepresentable {
    let motion: ReelMotion
    var rowH: CGFloat = Reel.baseRowH
    let onInteract: () -> Void

    func makeNSView(context: Context) -> InputView {
        let v = InputView(); v.motion = motion; v.onInteract = onInteract; v.rowH = rowH; return v
    }
    func updateNSView(_ v: InputView, context: Context) { v.motion = motion; v.onInteract = onInteract; v.rowH = rowH }

    final class InputView: NSView {
        weak var motion: ReelMotion?
        var onInteract: (() -> Void)?
        var rowH: CGFloat = Reel.baseRowH
        private var lastY: CGFloat = 0
        private var dragging = false
        private var idle: Timer?

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }

        override func mouseDown(with e: NSEvent) {
            guard let m = motion, !m.isSpinning else { return }
            onInteract?()
            lastY = e.locationInWindow.y
            dragging = true
            m.beginDrag()
            NSCursor.closedHand.push()
        }
        override func mouseDragged(with e: NSEvent) {
            guard dragging else { return }
            let y = e.locationInWindow.y
            motion?.drag(byRows: Double(y - lastY) / rowH)
            lastY = y
        }
        override func mouseUp(with e: NSEvent) {
            guard dragging else { return }
            dragging = false
            motion?.endDrag()
            NSCursor.pop()
        }
        override func scrollWheel(with e: NSEvent) {
            guard let m = motion, !m.isSpinning else { return }
            if e.hasPreciseScrollingDeltas && e.phase.isEmpty && e.momentumPhase.isEmpty {
                // 平滑滚动的鼠标(如罗技)只给连续数值、没有开始/结束:停下 120ms 就当松手
                if e.scrollingDeltaY == 0 { return }
                onInteract?()
                m.drag(byRows: -Double(e.scrollingDeltaY) / rowH)
                idle?.invalidate()
                idle = Timer.scheduledTimer(withTimeInterval: 0.12, repeats: false) { [weak m] _ in m?.endDrag() }
            } else if e.hasPreciseScrollingDeltas {        // 触控板 / 妙控鼠标
                if !e.momentumPhase.isEmpty { return }     // 系统惯性不用,自己算(才能停在整格上)
                if e.phase.contains(.began) { onInteract?(); m.beginDrag() }
                if e.phase.contains(.changed) { m.drag(byRows: -Double(e.scrollingDeltaY) / rowH) }
                if e.phase.contains(.ended) || e.phase.contains(.cancelled) { m.endDrag() }
            } else if e.scrollingDeltaY != 0 {             // 普通滚轮:一格一行
                onInteract?()
                m.wheelStep(e.scrollingDeltaY > 0 ? -1 : 1)
            }
        }
    }
}

func wrap(_ k: Int, _ n: Int) -> Int { ((k % n) + n) % n }

struct Reel: View {
    let items: [Option]
    @ObservedObject var motion: ReelMotion
    var highlight: Color? = nil   // 抽中后中间那条染成抽中项的颜色
    var ripple: Bool = false      // 抽中瞬间向外荡开一圈
    var showPrice: Bool = false   // 抽中后显示价格标签
    var onInteract: () -> Void = {}
    var k: CGFloat = 1
    static let baseRowH: CGFloat = 70
    var rowH: CGFloat { Reel.baseRowH * k }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14).fill(T.hair)
                .frame(height: rowH - 10 * k).padding(.horizontal, 14)
                .animation(.easeOut(duration: 0.35), value: highlight)
            if let h = highlight {
                RoundedRectangle(cornerRadius: 14).stroke(h, lineWidth: 2)
                    .frame(height: rowH - 10 * k).padding(.horizontal, 14)
                    .scaleEffect(x: ripple ? 1.05 : 1, y: ripple ? 1.35 : 1)
                    .opacity(ripple ? 0 : 0.7)
            }
            ZStack {
                if !items.isEmpty {
                    let base = Int(motion.pos.rounded(.down))
                    ForEach((base - 2)...(base + 3), id: \.self) { row in
                        let d = Double(row) - motion.pos
                        let o = items[wrap(row, items.count)]
                        HStack(spacing: 12 * k) {
                            Circle().fill(o.color).frame(width: 9 * k, height: 9 * k)
                            Text(o.name).font(.system(size: 30 * k, weight: .medium)).tracking(-0.5)
                                .foregroundStyle(T.t1).lineLimit(1).minimumScaleFactor(0.5)
                            // 摇完后,停在中间的那项旁边弹出价格
                            if showPrice, row == Int(motion.pos.rounded()), let pt = o.priceText {
                                Text(pt)
                                    .font(.system(size: 22 * k, weight: .regular).monospacedDigit())
                                    .foregroundStyle(T.t3)
                                    .padding(.leading, 4)
                                    .fixedSize()
                                    .transition(.asymmetric(
                                        insertion: .scale(scale: 0.6, anchor: .leading).combined(with: .opacity),
                                        removal: .opacity))
                            }
                        }
                        .padding(.horizontal, 24)
                        .opacity(o.weight > 0 ? 1 : 0.28)          // 奖池里抽完的那项
                        .frame(maxWidth: .infinity).frame(height: rowH)
                        .scaleEffect(1 - min(abs(d), 2) * 0.07)   // 离中间越远越小,有点滚筒的感觉
                        .offset(y: CGFloat(d) * rowH)
                    }
                }
            }
            .frame(height: rowH * 3)
            .clipped()
            .mask(LinearGradient(stops: [
                .init(color: .black.opacity(0.0), location: 0), .init(color: .black.opacity(0.25), location: 0.18),
                .init(color: .black, location: 0.4), .init(color: .black, location: 0.6),
                .init(color: .black.opacity(0.25), location: 0.82), .init(color: .black.opacity(0.0), location: 1),
            ], startPoint: .top, endPoint: .bottom))
            .allowsHitTesting(false)
            ReelInput(motion: motion, rowH: rowH, onInteract: onInteract)
        }
        .frame(height: rowH * 3)
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .modifier(CardBG(shape: RoundedRectangle(cornerRadius: 20),
                         shadow: motion.grabbing ? (10, 4, 0.04) : (18, 8, 0.06)))
        .scaleEffect(motion.grabbing ? 0.985 : 1)
        .animation(.spring(response: 0.28, dampingFraction: 0.7), value: motion.grabbing)
    }
}

// MARK: - 首页:左边大 Logo + 开始,右边方案列表

/// 大号 Logo:和 App 图标同款的胶囊,里面的彩点轻轻错开呼吸;悬停某个方案时换成它的颜色
struct HeroLogo: View {
    let colors: [Color]
    var k: CGFloat = 1
    var body: some View {
        TimelineView(.animation) { ctx in
            let t = ctx.date.timeIntervalSinceReferenceDate
            HStack(spacing: 20 * k) {
                ForEach(Array(colors.prefix(5).enumerated()), id: \.offset) { i, c in
                    Circle().fill(c)
                        .frame(width: 26 * k, height: 26 * k)
                        .scaleEffect(1 + 0.1 * sin(t * 2.2 - Double(i) * 0.8))
                }
            }
            .padding(.horizontal, 38 * k).frame(height: 92 * k)
            .modifier(CardBG(shape: Capsule(), shadow: (22, 10, 0.07)))
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: colors.count)
    }
}

struct PlanRow: View {
    let plan: Plan
    var kp: CGFloat = 1
    let renaming: Bool
    @Binding var draft: String
    var renameFocus: FocusState<UUID?>.Binding
    let onCommit: () -> Void
    @State private var hover = false

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 5) {
                    ForEach(Array(plan.colors.prefix(16).enumerated()), id: \.offset) { _, c in
                        Circle().fill(c).frame(width: 7 * kp, height: 7 * kp)
                    }
                    if plan.colors.isEmpty { Circle().stroke(T.t4, lineWidth: 1).frame(width: 7, height: 7) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.75), .init(color: .clear, location: 1)],
                                     startPoint: .leading, endPoint: .trailing))
                if renaming {
                    TextField("方案名", text: $draft)
                        .textFieldStyle(.plain).font(.system(size: 15 * kp, weight: .medium))
                        .focused(renameFocus, equals: plan.id)
                        .onSubmit(onCommit)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(RoundedRectangle(cornerRadius: 8).fill(T.field))
                        .padding(.horizontal, -8)
                } else {
                    Text(plan.name).font(.system(size: 15 * kp, weight: .medium)).foregroundStyle(T.t1).lineLimit(1)
                }
            }
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                .foregroundStyle(hover ? T.t2 : T.t4)
        }
        .padding(.horizontal, 14).padding(.vertical, 13)
        .background(RoundedRectangle(cornerRadius: 14).fill(hover ? T.hair : .clear))
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
    }
}

/// 两指往右划 = 返回首页(只认明显的横向划动)
final class SwipeBack {
    private var monitor: Any?
    private var acc: CGFloat = 0
    private var fired = false
    func install(_ action: @escaping () -> Void) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] e in
            guard let self, e.hasPreciseScrollingDeltas, e.momentumPhase.isEmpty else { return e }
            if e.phase.contains(.began) { acc = 0; fired = false }
            if abs(e.scrollingDeltaX) > abs(e.scrollingDeltaY) * 1.5 { acc += e.scrollingDeltaX }
            if !fired, acc > 90 { fired = true; action() }
            return e
        }
    }
}

extension Notification.Name {
    static let goHome = Notification.Name("lottery.goHome")
    static let importJSON = Notification.Name("lottery.importJSON")
}

// MARK: - 主界面

enum Phase: Equatable { case idle, spinning, rewinding, done(Option) }

extension Notification.Name { static let rewind = Notification.Name("lottery.rewind") }

struct ContentView: View {
    @StateObject private var store = Store()
    // 用 @State 持有而不是 @StateObject:转轴每帧刷新只重画转轴,不连带右边面板
    @State private var motion = ReelMotion()
    @State private var phase: Phase = .idle
    @State private var breathe = false
    @State private var ripple = false
    @FocusState private var focused: UUID?
    @State private var onHome = true
    @State private var k: CGFloat = 1
    @AppStorage("glassTheme") private var glassTheme = false
    @State private var previewID: UUID?
    @State private var renamingID: UUID?
    @State private var draft = ""
    @FocusState private var renameFocus: UUID?
    @State private var dropTarget = false
    @State private var showNew = false
    @State private var swipe = SwipeBack()

    var winnerColor: Color? {
        if case .done(let o) = phase { return o.color }
        return nil
    }

    var body: some View {
        GeometryReader { g in
        HStack(spacing: 0) {
            ZStack {
                if onHome { hero.transition(.opacity.combined(with: .scale(scale: 0.94))) }
                else { stage.transition(.opacity.combined(with: .scale(scale: 1.04))) }
            }
            .frame(minWidth: 380, maxWidth: .infinity)
            ZStack {
                if onHome { plansPanel.transition(.move(edge: .leading).combined(with: .opacity)) }
                else { panel.transition(.move(edge: .trailing).combined(with: .opacity)) }
            }
            .frame(width: min(330 * k, 440))
        }
        .onAppear { k = scale(for: g.size) }
        .onChange(of: g.size) { _, sz in k = scale(for: sz) }
        }
        .frame(minWidth: 760, minHeight: 540)
        // 点空白处:让输入框交出光标
        .background(Color.clear.contentShape(Rectangle()).onTapGesture {
            focused = nil
            renameFocus = nil
            NSApp.keyWindow?.makeFirstResponder(nil)
        })
        .background {
            T.bg.ignoresSafeArea()   // 玻璃主题也用素底(彩色光斑背景用户不喜欢,GlassBackdrop 先留着不用)
        }
        .environment(\.glassTheme, glassTheme)
        .onAppear {
            swipe.install { NotificationCenter.default.post(name: .goHome, object: nil) }
            withAnimation(.easeInOut(duration: 1.9).repeatForever(autoreverses: true)) { breathe = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .rewind)) { _ in if !onHome { rewind() } }
        .onReceive(NotificationCenter.default.publisher(for: .goHome)) { _ in goHome() }
        .sheet(isPresented: $showNew) {
            NewPlanSheet { name, pool in
                showNew = false
                var id: UUID?
                withAnimation(.easeOut(duration: 0.2)) { id = store.newPlan(name: name, pool: pool) }
                if let id { DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { openPlan(id) } }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .importJSON)) { _ in pickJSON() }
        .onChange(of: store.options) { _, _ in
            // 改了选项后,中间那格如果已经不是抽中的那项,就收起结果
            if case .done(let o) = phase, centerItem?.id != o.id { withAnimation { phase = .idle } }
        }
    }

    // 左:舞台
    var stage: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 40)
            Reel(items: store.reelItems, motion: motion, highlight: winnerColor, ripple: ripple,
                 showPrice: winnerColor != nil, k: k) {
                if case .done = phase { withAnimation(.easeOut(duration: 0.2)) { phase = .idle } }
            }
            status.frame(height: 26 * k).padding(.top, 20 * k)
            Spacer(minLength: 20).frame(maxHeight: 70 * k)
            Button(action: spin) {
                HStack(spacing: 8 * k) {
                    Image(systemName: "dice").font(.system(size: 15 * k, weight: .regular)).opacity(0.9)
                    Text(phase == .spinning ? "摇奖中" : "摇一下")
                }
            }
            .buttonStyle(PillButtonStyle(breathing: breathe && phase != .spinning, k: k))
            .keyboardShortcut(.return, modifiers: .command)
            .focusEffectDisabled()
            .disabled(phase == .spinning || phase == .rewinding || store.valid.isEmpty)
            .opacity(store.valid.isEmpty ? 0.4 : 1)
            historyRow.frame(height: 30).padding(.top, 26 * k)
            Spacer(minLength: 26)
        }
        // 一整列:宽度有上限、在左半边居中;返回键挂在这一列的左上角
        .padding(.horizontal, 34)
        .frame(maxWidth: 432 * k + 68)
        .overlay(alignment: .topLeading) {
            // 返回键:左边对齐转轴卡片,上沿对齐右边卡片(方案 B 存在 git 标签 back-button-B)
            GlassBack(size: 32 * min(k, 1.25), action: goHome)
                .padding(.leading, 34).padding(.top, 16)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 10)
    }

    @ViewBuilder var status: some View {
        switch phase {
        case .idle:
            if store.isPool && !store.reelItems.isEmpty && store.valid.isEmpty {
                Text("奖池抽完了 · ⌘R 全部放回去").font(.system(size: 13)).foregroundStyle(T.t3)
            } else if store.valid.isEmpty {
                Text("先在右边写几个选项").font(.system(size: 13)).foregroundStyle(T.t3)
            }
        case .spinning:
            HStack(spacing: 2) { Shimmer(text: "命运正在转动"); JumpDots() }
        case .rewinding:
            Shimmer(text: "时光倒流")
        case .done(let o):
            HStack(spacing: 7) {
                Text("抽中「\(o.name)」").font(.system(size: 14, weight: .medium)).foregroundStyle(T.t1)
            }
            .transition(.opacity.combined(with: .offset(y: 4)))
        }
    }

    var historyRow: some View {
        HStack(spacing: 6) {
            if !store.history.isEmpty {
                ForEach(Array(store.history.prefix(6).enumerated()), id: \.offset) { i, o in
                    HStack(spacing: 5) {
                        Circle().fill(o.color).frame(width: 6, height: 6)
                        Text(o.name).font(.system(size: 11.5, weight: .medium)).lineLimit(1)
                    }
                    .foregroundStyle(T.t2)
                    .padding(.horizontal, 9).padding(.vertical, 4)
                    .background(Capsule().fill(T.hair))
                    .opacity(1 - Double(i) * 0.12)
                }
            }
        }
    }

    // 右:选项面板
    var panel: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 标题栏:「平均分配」作用于整张列表,放在右上角,不管选项多少都在原位
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: 10) {
                    Text(store.current?.name ?? "选项").font(.system(size: 17 * kp, weight: .semibold)).lineLimit(1)
                }
                Spacer()
                if let t = store.pinnedTotalWarning {
                    Text("合计 \(fmtPct(t))")
                        .font(.system(size: 12 * kp, weight: .medium).monospacedDigit())
                        .foregroundStyle(Color(nsColor: NSColor(hex: 0xb9752f)))
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Capsule().fill(Color(nsColor: NSColor(hex: 0xb9752f)).opacity(0.12)))
                        .help("每一项都是你拨的,加起来不是 100%;抽奖时按它们的比例换算")
                        .transition(.opacity)
                }
                if !store.isPool {
                    ModeButton(mode: store.mode, kp: kp) { m in
                        withAnimation(.easeOut(duration: 0.3)) { store.setMode(m) }
                    }
                }
            }
            .padding(.leading, 18).padding(.trailing, 14).padding(.top, 22).padding(.bottom, 10)

            // 三段:顶部标题固定 / 中间列表可滚动(不显示滚动条)/ 底部「添加选项」固定
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    ScrollView {
                        rows.padding(.bottom, 8)
                    }
                    .scrollIndicators(.never)
                    .mask(LinearGradient(stops: [
                        .init(color: .black, location: 0), .init(color: .black, location: 0.92),
                        .init(color: .black.opacity(0), location: 1),
                    ], startPoint: .top, endPoint: .bottom))
                    addRow(proxy: proxy)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .modifier(CardBG(shape: RoundedRectangle(cornerRadius: 20)))
        .padding(.vertical, 16).padding(.trailing, 16)
    }

    var rows: some View {
        VStack(spacing: 0) {
            ForEach($store.options) { $o in
                OptionRow(option: $o, kp: kp, pct: store.percent(o), pool: store.isPool,
                          cap: 100 - store.pinnedOthers(o.id),
                          onDial: { n in withAnimation(.easeOut(duration: 0.15)) { store.setPercent(o.id, n) } },
                          othersTotal: store.total - (o.valid ? o.weight : 0), focus: $focused,
                          onCycleColor: { withAnimation(.easeOut(duration: 0.2)) { store.cycleColor(o.id) } },
                          onWeightEdit: { store.markCustom() }) {
                    withAnimation(.easeOut(duration: 0.2)) { store.options.removeAll { $0.id == o.id }; store.reshare() }
                }
                .id(o.id)
                Divider().overlay(T.hair).padding(.leading, 36).padding(.trailing, 12)
            }
        }
        .padding(.horizontal, 6)
    }

    func addRow(proxy: ScrollViewProxy?) -> some View {
        AddRow {
            var newID: UUID?
            withAnimation(.easeOut(duration: 0.2)) { newID = store.add(); if let id = newID { store.reshareAfterAdd(id); store.reshare() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                if let id = newID { withAnimation(.easeOut(duration: 0.25)) { proxy?.scrollTo(id, anchor: .bottom) } }
                focused = newID
            }
        }
        .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 22)
    }

    func fmtNum(_ v: Double) -> String {
        v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
    }

    /// 右侧卡片放大得温和一点
    var kp: CGFloat { 1 + (k - 1) * 0.55 }

    func scale(for sz: CGSize) -> CGFloat {
        max(1, min(sz.width / 860, sz.height / 580, 1.6))
    }

    // MARK: 首页

    var heroPlan: Plan? { store.plan(previewID) ?? store.plan(store.lastUsedID) ?? store.plans.first }

    var hero: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 40)
            HeroLogo(colors: {
                let c = heroPlan?.colors ?? []
                return c.isEmpty ? [0, 2, 1].map { T.cats[$0] } : c
            }(), k: k)
            Text(heroPlan?.name ?? " ")
                .font(.system(size: 22 * k, weight: .semibold)).foregroundStyle(T.t1)
                .padding(.top, 30 * k)
                .contentTransition(.opacity)
                .animation(.easeOut(duration: 0.2), value: heroPlan?.id)
            Spacer(minLength: 40).frame(maxHeight: 130 * k)
            Button { if let p = heroPlan { openPlan(p.id) } } label: {
                HStack(spacing: 8 * k) {
                    Text("开始")
                    Image(systemName: "arrow.right").font(.system(size: 13 * k, weight: .semibold))
                }
            }
            .buttonStyle(PillButtonStyle(breathing: false, k: k))
            .keyboardShortcut(.return, modifiers: .command)
            .focusEffectDisabled()
            .disabled(heroPlan == nil)
            .opacity(heroPlan == nil ? 0.4 : 1)
            Spacer(minLength: 40)
        }
        .padding(.horizontal, 10)
    }

    var plansPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("方案").font(.system(size: 17 * kp, weight: .semibold))
                .padding(.horizontal, 18).padding(.top, 22).padding(.bottom, 10)
            ScrollView {
                VStack(spacing: 2) {
                    ForEach(store.plans) { p in
                        PlanRow(plan: p, kp: kp, renaming: renamingID == p.id, draft: $draft,
                                renameFocus: $renameFocus, onCommit: commitRename)
                            .onTapGesture { if renamingID != p.id { openPlan(p.id) } }
                            .onHover { if $0 { previewID = p.id } else if previewID == p.id { previewID = nil } }
                            .contextMenu {
                                Button("重命名") { startRename(p) }
                                Button("复制") { withAnimation { store.duplicate(p.id) } }
                                Button("导出 JSON…") { exportPlan(p) }
                                Divider()
                                Button("删除") { confirmDelete(p) }
                            }
                    }
                }
                .padding(.horizontal, 8).padding(.bottom, 8)
            }
            .scrollIndicators(.never)
            .mask(LinearGradient(stops: [
                .init(color: .black, location: 0), .init(color: .black, location: 0.92),
                .init(color: .black.opacity(0), location: 1),
            ], startPoint: .top, endPoint: .bottom))
            AddRow(title: "新方案") { showNew = true }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 22)
        }
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(T.acc.opacity(dropTarget ? 0.35 : 0), lineWidth: 2))
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .modifier(CardBG(shape: RoundedRectangle(cornerRadius: 20)))
        .padding(.vertical, 16).padding(.trailing, 16)
        // 把 .json 文件拖进来 = 导入成新方案
        .onDrop(of: [.fileURL], isTargeted: $dropTarget) { providers in
            for pr in providers {
                _ = pr.loadObject(ofClass: URL.self) { url, _ in
                    guard let url, url.pathExtension.lowercased() == "json" else { return }
                    DispatchQueue.main.async {
                        var ok = false
                        withAnimation { ok = store.importJSON(url) }
                        if !ok { importFailed(url) }
                    }
                }
            }
            return true
        }
        .animation(.easeOut(duration: 0.15), value: dropTarget)
    }

    func openPlan(_ id: UUID) {
        commitRename()
        store.open(id)
        motion.pos = 0
        phase = .idle
        previewID = nil
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { onHome = false }
    }

    func goHome() {
        guard !onHome, phase != .spinning, phase != .rewinding, !motion.isSpinning else { return }
        focused = nil
        NSApp.keyWindow?.makeFirstResponder(nil)
        withAnimation(.easeOut(duration: 0.2)) { store.pruneEmpty() }
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { onHome = true }
    }

    func startRename(_ p: Plan) {
        draft = p.name
        renamingID = p.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { renameFocus = p.id }
    }

    func commitRename() {
        guard let id = renamingID else { return }
        store.rename(id, draft)
        renamingID = nil
    }

    func confirmDelete(_ p: Plan) {
        let a = NSAlert()
        a.messageText = "删除「\(p.name)」?"
        a.informativeText = "里面的 \(p.options.count) 个选项会一起删掉,删了找不回来。"
        a.addButton(withTitle: "删除")
        a.addButton(withTitle: "取消")
        a.buttons.first?.hasDestructiveAction = true
        if a.runModal() == .alertFirstButtonReturn { withAnimation { store.delete(p.id) } }
    }

    func exportPlan(_ p: Plan) {
        let sp = NSSavePanel()
        sp.nameFieldStringValue = p.name + ".json"
        sp.allowedContentTypes = [.json]
        if sp.runModal() == .OK, let url = sp.url { store.exportJSON(p.id, to: url) }
    }

    func importFailed(_ url: URL) {
        let a = NSAlert()
        a.messageText = "「\(url.lastPathComponent)」导入不了"
        a.informativeText = "里面没找到能用的选项。格式参考仓库里的 docs/导入格式.md。"
        a.runModal()
    }

    func pickJSON() {
        let op = NSOpenPanel()
        op.allowedContentTypes = [.json]
        op.allowsMultipleSelection = true
        if op.runModal() == .OK {
            for u in op.urls {
                var ok = false
                withAnimation { ok = store.importJSON(u) }
                if !ok { importFailed(u) }
            }
            if !onHome { withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) { onHome = true } }
        }
    }

    // MARK: 动作

    var centerItem: Option? {
        let v = store.reelItems
        return v.isEmpty ? nil : v[wrap(Int(motion.pos.rounded()), v.count)]
    }

    /// ⌘R:沿着转过的路倒转回起点,历史记录从最新的开始一个个收回
    func rewind() {
        guard phase != .spinning, phase != .rewinding, !motion.isSpinning else { return }
        guard !store.history.isEmpty || motion.pos != 0 || store.isPool else { return }
        let dist = abs(motion.pos)
        let dur = min(2.6, max(1.0, 0.8 + dist * 0.03))
        let n = store.history.count
        ripple = false
        withAnimation(.easeOut(duration: 0.2)) { phase = .rewinding }
        motion.spin(to: 0, duration: dur, inOut: true) {
            withAnimation(.easeOut(duration: 0.25)) { phase = .idle; store.history.removeAll(); store.refill() }
        }
        for i in 0..<n {
            DispatchQueue.main.asyncAfter(deadline: .now() + dur * Double(i + 1) / Double(n + 1)) {
                withAnimation(.easeIn(duration: 0.18)) { if !store.history.isEmpty { store.history.removeFirst() } }
            }
        }
    }

    func spin() {
        guard phase != .spinning, phase != .rewinding, !motion.isSpinning, let winner = store.draw() else { return }
        let v = store.reelItems
        guard let wi = v.firstIndex(where: { $0.id == winner.id }) else { return }
        // 至少转 28 行,再补到正好停在抽中的那项上
        var target = motion.pos.rounded() + 28
        target += Double(wrap(wi - wrap(Int(target), v.count), v.count))
        withAnimation(.easeOut(duration: 0.15)) { phase = .spinning }
        motion.spin(to: target, duration: 3.2) {
            withAnimation(.easeOut(duration: 0.22)) {
                phase = .done(winner)
                ripple = false
                store.history.insert(winner, at: 0)
                store.consume(winner.id)          // 奖池:抽中的少一个
            }
            NSSound(named: "Pop")?.play()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                withAnimation(.easeOut(duration: 0.9)) { ripple = true }
            }
        }
    }
}

/// 液态玻璃圆形返回键(macOS 26+ 用系统 glassEffect,老系统退回毛玻璃)
struct GlassBack: View {
    var size: CGFloat = 30
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left")
                .font(.system(size: size * 0.43, weight: .semibold))
                .foregroundStyle(hover ? T.t1 : T.t2)
                .offset(x: -0.5)
                .frame(width: size, height: size)
                .contentShape(Circle())
        }
        .buttonStyle(.plain).focusEffectDisabled()
        .modifier(GlassCircle())
        .help("返回首页 ⌘[")
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.15), value: hover)
    }
}

struct GlassCircle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(macOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: Circle())
        } else {
            content.background(Circle().fill(.ultraThinMaterial))
                .overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.08), radius: 6, y: 2)
        }
    }
}

/// 右上角的概率模式按钮:点开一个小浮层选 平均 / 随机 / 自定义
struct ModeButton: View {
    let mode: WeightMode
    var kp: CGFloat = 1
    let onPick: (WeightMode) -> Void
    @State private var open = false
    @State private var hover = false

    var body: some View {
        Button { open.toggle() } label: {
            HStack(spacing: 5) {
                Image(systemName: mode.icon).font(.system(size: 11 * kp, weight: .semibold))
                Text(mode.title).font(.system(size: 13 * kp, weight: .medium))
                Image(systemName: "chevron.down").font(.system(size: 8 * kp, weight: .bold)).opacity(0.6)
            }
            .foregroundStyle(hover || open ? T.t1 : T.t2)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(hover || open ? T.hair : .clear))
            .contentShape(Capsule())
            .contentTransition(.opacity)
            .animation(.easeOut(duration: 0.2), value: mode)
        }
        .buttonStyle(.plain).focusEffectDisabled()
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(spacing: 2) {
                ForEach(WeightMode.allCases, id: \.self) { m in
                    ModeItem(m: m, selected: m == mode) {
                        onPick(m)
                        if m != .random { open = false }   // 随机可以连点,多随几次
                    }
                }
            }
            .padding(6)
            .frame(width: 168)
        }
    }
}

struct ModeItem: View {
    let m: WeightMode
    let selected: Bool
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: m.icon).font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(T.t2).frame(width: 16)
                Text(m == .random && selected ? "再随机一次" : m.title)
                    .font(.system(size: 13.5, weight: .medium)).foregroundStyle(T.t1)
                Spacer()
                if selected { Image(systemName: "checkmark").font(.system(size: 11, weight: .bold)).foregroundStyle(T.t1) }
            }
            .padding(.horizontal, 10).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(hover ? T.hair : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).focusEffectDisabled()
        .onHover { hover = $0 }
    }
}

struct NewPlanSheet: View {
    let onCreate: (String, Bool) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var pool = false
    @FocusState private var nameFocus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("新方案").font(.system(size: 18, weight: .semibold))
            TextField("起个名字,比如「今天吃什么」", text: $name)
                .textFieldStyle(.plain).font(.system(size: 16, weight: .medium))
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(RoundedRectangle(cornerRadius: 14).fill(T.field))
                .focused($nameFocus)
            HStack(spacing: 12) {
                KindCard(icon: "infinity", title: "概率", desc: "每次都可能抽到任意一项,可以一直抽", selected: !pool) { pool = false }
                KindCard(icon: "shippingbox", title: "奖池", desc: "抽一次少一个,抽完为止", selected: pool) { pool = true }
            }
            HStack(spacing: 10) {
                Spacer()
                Button("取消") { dismiss() }
                    .buttonStyle(.plain).font(.system(size: 14, weight: .medium)).foregroundStyle(T.t2)
                    .padding(.horizontal, 14).padding(.vertical, 9)
                    .keyboardShortcut(.cancelAction)
                Button {
                    let n = name.trimmingCharacters(in: .whitespaces)
                    onCreate(n.isEmpty ? "新方案" : n, pool)
                } label: {
                    Text("创建").font(.system(size: 14, weight: .medium)).foregroundStyle(T.accInk)
                        .padding(.horizontal, 22).padding(.vertical, 9)
                        .background(Capsule().fill(T.acc))
                }
                .buttonStyle(.plain).keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 440)
        .background(T.surface)
        .onAppear { nameFocus = true }
    }
}

struct KindCard: View {
    let icon: String
    let title: String
    let desc: String
    let selected: Bool
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium))
                    .foregroundStyle(selected ? T.t1 : T.t2)
                Text(title).font(.system(size: 15, weight: .semibold)).foregroundStyle(T.t1)
                Text(desc).font(.system(size: 12)).foregroundStyle(T.t2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 118, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 14).fill(selected ? T.hair : (hover ? T.hair.opacity(0.6) : .clear)))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .strokeBorder(selected ? T.acc : T.hair, lineWidth: selected ? 1.5 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain).focusEffectDisabled()
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.15), value: selected)
    }
}

struct HeaderTextButton: View {
    let title: String
    let icon: String
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 11, weight: .semibold))
                Text(title).font(.system(size: 13, weight: .medium))
            }
            .foregroundStyle(hover ? T.t1 : T.t2)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(Capsule().fill(hover ? T.hair : .clear))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain).focusEffectDisabled()
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
    }
}

struct AddRow: View {
    var title = "添加选项"
    let action: () -> Void
    @State private var hover = false
    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "plus").font(.system(size: 13, weight: .semibold))
                Text(title).font(.system(size: 14, weight: .medium))
            }
            .foregroundStyle(hover ? T.t1 : T.t2)
            .frame(maxWidth: .infinity).frame(height: 46)
            .background(RoundedRectangle(cornerRadius: 14).fill(hover ? T.hair : T.field))
            .overlay(RoundedRectangle(cornerRadius: 14)
                .strokeBorder(T.t4, style: StrokeStyle(lineWidth: 1, dash: [4, 4])))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain).focusEffectDisabled()
        .onHover { hover = $0 }
        .animation(.easeOut(duration: 0.12), value: hover)
    }
}

struct OptionRow: View {
    @Binding var option: Option
    var kp: CGFloat = 1
    let pct: Double
    var pool: Bool = false
    var cap: Double = 100                // 概率拨轮的上限(别的钉住的占了多少就少多少)
    var onDial: (Double) -> Void = { _ in }
    var othersTotal: Double = 0          // 其他选项的权重合计,拖动时用来反算
    var focus: FocusState<UUID?>.Binding
    let onCycleColor: () -> Void
    var onWeightEdit: () -> Void = {}
    let onDelete: () -> Void
    @State private var rowHover = false
    @State private var xHover = false
    @State private var nameHover = false
    @State private var barHover = false
    @State private var dragging = false
    @State private var lastTick = -1
    @State private var dialStart: Double = 0
    @State private var dialLive: Double = 0

    /// 条的填充比例
    var fill: Double {
        if pool {
            let ini = option.initial ?? option.weight
            return ini > 0 ? option.weight / ini : 0
        }
        return pct / 100
    }
    var readout: String {
        if pool { return "剩 \(Int(option.weight))" }
        return fmtPct(option.pinned == true ? option.weight : pct)   // 钉住的显示你拨的那个数
    }
    /// 钉住的数字深色,自动分配的浅色;没有任何钉子时都用中灰
    var readoutColor: Color {
        if dragging { return T.t1 }
        guard let p = option.pinned else { return T.t2 }
        return p ? T.t1 : T.t3
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10 * kp) {
            Circle().fill(option.color).frame(width: 10 * kp, height: 10 * kp)
                .padding(.top, 8 * kp)                      // 和名字那一行居中对齐
                .onTapGesture(perform: onCycleColor)
                .help("点一下换颜色")
            VStack(alignment: .leading, spacing: 4 * kp) {
                // 名字:平时就是一行字,鼠标移上去或正在改时才有浅底
                TextField("写个选项", text: $option.name)
                    .focused(focus, equals: option.id)
                    .onSubmit { endEditing() }          // 回车 = 写完了,光标离开,不留全选高亮
                    .textFieldStyle(.plain).font(.system(size: 14.5 * kp, weight: .medium))
                    .foregroundStyle(T.t1)
                    .padding(.horizontal, 7).padding(.vertical, 4)
                    .background(RoundedRectangle(cornerRadius: 8)
                        .fill(nameHover || focus.wrappedValue == option.id ? T.field : .clear))
                    .padding(.horizontal, -7)
                    .onHover { nameHover = $0 }
                dial
            }
            // 右边只留一个读数,作为这一行的「答案」
            Text(readout)
                .font(.system(size: 14 * kp, weight: .medium).monospacedDigit())
                .foregroundStyle(readoutColor)
                .frame(width: 50 * kp, alignment: .trailing)
                .padding(.top, 4 * kp)
                .contentTransition(.numericText())
                .animation(.easeOut(duration: 0.15), value: readout)
            // × 平时隐藏,鼠标移到这一行才出现
            Button(action: onDelete) {
                Image(systemName: "xmark").font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(xHover ? T.danger : T.t3)
                    .frame(width: 18, height: 18)
                    .contentShape(Rectangle())
            }
            .padding(.top, 4 * kp)
            .buttonStyle(.plain).focusEffectDisabled().help("删除")
            .onHover { xHover = $0 }
            .opacity(rowHover ? 1 : 0)
        }
        .padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 8)
        .contentShape(Rectangle())
        .onHover { rowHover = $0 }
        .animation(.easeOut(duration: 0.15), value: rowHover)
    }

    /// 拨轮(iPhone 那种):按下后比例条变成一把刻度尺,中间指针不动,尺子跟着手指左右走,
    /// 每过一格「咔哒」一下。往左拖数值变大,往右拖变小。
    var dial: some View {
        GeometryReader { g in
            let w = g.size.width
            let thick: CGFloat = barHover ? 6 : 3
            ZStack(alignment: .leading) {
                if dragging {
                    let live = dialLive
                    let maxV = dialMax
                    Canvas { ctx, size in
                        let cx = size.width / 2
                        let lo = max(0, Int(floor(live - Double(cx / OptionRow.tickGap))) - 1)
                        let hi = min(Int(maxV), Int(ceil(live + Double(cx / OptionRow.tickGap))) + 1)
                        if lo <= hi {
                            for k in lo...hi {
                                let x = cx + CGFloat(Double(k) - live) * OptionRow.tickGap
                                let major = k % 5 == 0
                                let h: CGFloat = major ? 14 : 7
                                let r = CGRect(x: x - 0.75, y: (size.height - h) / 2, width: 1.5, height: h)
                                ctx.fill(Path(roundedRect: r, cornerRadius: 0.75), with: .color(major ? T.t2 : T.t4))
                            }
                        }
                    }
                    .mask(LinearGradient(stops: [
                        .init(color: .clear, location: 0), .init(color: .black, location: 0.28),
                        .init(color: .black, location: 0.72), .init(color: .clear, location: 1),
                    ], startPoint: .leading, endPoint: .trailing))
                    // 固定在正中间的指针
                    Capsule().fill(option.color)
                        .frame(width: 3, height: 20)
                        .offset(x: w / 2 - 1.5)
                } else {
                    Capsule().fill(T.hair).frame(height: thick)
                    Capsule().fill(option.color.opacity(0.9))
                        .frame(width: max(fill > 0 ? thick : 0, w * fill), height: thick)
                }
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0)
                .onChanged { v in
                    if !dragging {
                        dialStart = pool ? option.weight : min(dialMax, (option.pinned == true ? option.weight : pct).rounded())
                        dialLive = dialStart
                        lastTick = Int(dialStart)
                        withAnimation(.easeOut(duration: 0.15)) { dragging = true }
                    }
                    // 尺子跟着手走:往左拖 = 数值变大
                    dialLive = min(dialMax, max(0, dialStart - Double(v.translation.width / OptionRow.tickGap)))
                    let n = Int(dialLive.rounded())
                    if n != lastTick { lastTick = n; thump(); apply(Double(n)) }
                }
                .onEnded { _ in
                    withAnimation(.easeOut(duration: 0.2)) { dragging = false }
                    lastTick = -1
                })
            .onHover { barHover = $0 }
            .animation(.spring(response: 0.25, dampingFraction: 0.8), value: thick)
        }
        .frame(height: 20)
        .help(pool ? "按住左右拖,像拨轮一样设置放几个" : "按住左右拖,像拨轮一样调概率")
    }

    static let tickGap: CGFloat = 11        // 一格多宽:疏朗一点
    var dialMax: Double { pool ? 99 : max(0, cap.rounded(.down)) }

    /// 把拨到的整数写回去:奖池 = 个数;概率 = 让它正好占这个百分比
    func apply(_ n: Double) {
        if pool {
            if n != option.weight || option.initial != n { option.weight = n; option.initial = n; onWeightEdit() }
        } else {
            onDial(n)                    // 钉在 n%,其余没钉的自动补齐
        }
    }

    func endEditing() {
        focus.wrappedValue = nil
        NSApp.keyWindow?.makeFirstResponder(nil)
    }

    /// Mac 触控板最重的那一档
    func thump() {
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

@main
struct LotteryApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    var body: some Scene {
        WindowGroup("摇奖机") {
            ContentView()
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 860, height: 580)
        .windowResizability(.contentMinSize)
        .commands {
            CommandMenu("样式") {
                Button("液态玻璃 开/关") {
                    let d = UserDefaults.standard
                    d.set(!d.bool(forKey: "glassTheme"), forKey: "glassTheme")
                }
                .keyboardShortcut("g", modifiers: .command)
            }
            CommandGroup(after: .newItem) {
                Button("导入 JSON…") { NotificationCenter.default.post(name: .importJSON, object: nil) }
                    .keyboardShortcut("o", modifiers: .command)
                Button("返回首页") { NotificationCenter.default.post(name: .goHome, object: nil) }
                    .keyboardShortcut("[", modifiers: .command)
                Button("重新开始") { NotificationCenter.default.post(name: .rewind, object: nil) }
                    .keyboardShortcut("r", modifiers: .command)
            }
        }
    }
}
