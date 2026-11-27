// SnowDesk: snow falls over your Mac and piles up on top of your real windows.
// Move or close a window and its snow tumbles down and lands on the windows below (or the ground).
// Snow slides off window edges onto whatever is underneath. Snowmen get knocked off and plop into the snow.
// The little tractor plows the ground snow into a heap, pushes it along and dumps it at the screen edge.
// Menu bar app (❄). Clicks pass straight through.
import AppKit
import SpriteKit

let bucketW: CGFloat = 4
let maxPile: CGFloat = 16
let groundCap: CGFloat = 16
var snowWhite: NSColor { NSColor(calibratedRed: 0.95, green: 0.97, blue: 1, alpha: 1) }
var snowEdge: NSColor { NSColor(calibratedRed: 0.75, green: 0.82, blue: 0.95, alpha: 0.9) }

struct Win { let id: Int; let rect: CGRect }   // global Cocoa coords (y up)
typealias Hit = (id: Int?, b: Int, y: CGFloat)

final class Pile {
    var rect: CGRect
    var h: [CGFloat]
    var spill: [CGFloat] = [0, 0]
    init(_ r: CGRect) { rect = r; h = Array(repeating: 0, count: max(1, Int(r.width / bucketW))) }
}

final class Clump {
    let node: SKSpriteNode; var p: CGPoint; var v: CGVector; let amt: CGFloat; let r: CGFloat; let src: Int?
    init(_ n: SKSpriteNode, _ p: CGPoint, _ v: CGVector, _ amt: CGFloat, _ r: CGFloat, _ src: Int?) { node = n; self.p = p; self.v = v; self.amt = amt; self.r = r; self.src = src }
}

final class Snowman {
    enum St { case idle, standing, falling, buried, plowed }
    let node: SKNode
    var st: St = .idle
    var win = 0, rect = CGRect.zero, off: CGFloat = 0, skip: Int? = nil
    var v = CGVector.zero, spin: CGFloat = 0, timer: CGFloat = 0
    init(_ n: SKNode) { node = n }
}

// add `amount` of snow around bucket b with a triangle spread of radius r (weights sum to (r+1)^2)
func deposit(_ arr: inout [CGFloat], _ b: Int, _ amount: CGFloat, _ r: Int, _ cap: CGFloat) {
    guard amount > 0, !arr.isEmpty else { return }
    let wsum = CGFloat((r + 1) * (r + 1))
    for o in -r...r {
        let j = b + o
        guard j >= 0 && j < arr.count, arr[j] < cap else { continue }
        arr[j] = min(cap, arr[j] + amount * CGFloat(r + 1 - abs(o)) / wsum)
    }
}

func fetchWindows() -> [Win] {
    guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else { return [] }
    let mainH = NSScreen.screens.first?.frame.height ?? 0
    let me = ProcessInfo.processInfo.processIdentifier
    var out: [Win] = []
    for w in list {
        guard let layer = w[kCGWindowLayer as String] as? Int, layer == 0,
              let pid = w[kCGWindowOwnerPID as String] as? Int32, pid != me,
              let num = w[kCGWindowNumber as String] as? Int,
              let bd = w[kCGWindowBounds as String] as? NSDictionary,
              let r = CGRect(dictionaryRepresentation: bd as CFDictionary) else { continue }
        let alpha = (w[kCGWindowAlpha as String] as? Double) ?? 1
        if alpha < 0.1 || r.width < 120 || r.height < 80 { continue }
        out.append(Win(id: num, rect: CGRect(x: r.minX, y: mainH - r.maxY, width: r.width, height: r.height)))
    }
    return out
}

func circleTexture(_ d: CGFloat) -> SKTexture {
    let img = NSImage(size: NSSize(width: d, height: d), flipped: false) { rect in
        let g = NSGradient(colors: [NSColor(white: 1, alpha: 1), NSColor(white: 1, alpha: 0)])
        g?.draw(in: NSBezierPath(ovalIn: rect), relativeCenterPosition: .zero)
        return true
    }
    return SKTexture(image: img)
}

func ballTexture(_ d: CGFloat) -> SKTexture {
    let img = NSImage(size: NSSize(width: d, height: d), flipped: false) { rect in
        let path = NSBezierPath(ovalIn: rect.insetBy(dx: 1, dy: 1))
        snowWhite.setFill(); path.fill()
        let g = NSGradient(colors: [NSColor(white: 1, alpha: 0), NSColor(calibratedRed: 0.66, green: 0.74, blue: 0.92, alpha: 0.75)])
        g?.draw(in: path, relativeCenterPosition: NSPoint(x: -0.35, y: 0.4))
        return true
    }
    return SKTexture(image: img)
}

// the snowman's pivot is its middle (so it tumbles nicely); its feet are 34 pt below the node's position
func makeSnowman(_ i: Int) -> SKNode {
    let outer = SKNode(); let n = SKNode(); n.position = CGPoint(x: 0, y: -34); outer.addChild(n)
    func ball(_ r: CGFloat, _ y: CGFloat) { let b = SKShapeNode(circleOfRadius: r); b.fillColor = NSColor(calibratedRed: 0.96, green: 0.97, blue: 1, alpha: 1); b.strokeColor = NSColor(calibratedRed: 0.62, green: 0.7, blue: 0.85, alpha: 0.8); b.lineWidth = 1.2; b.position = CGPoint(x: 0, y: y); n.addChild(b) }
    ball(15, 15); ball(11, 39); ball(8, 57)
    let coal = NSColor(calibratedWhite: 0.1, alpha: 1)
    for x in [-3.0, 3.0] { let e = SKShapeNode(circleOfRadius: 1.4); e.fillColor = coal; e.strokeColor = .clear; e.position = CGPoint(x: x, y: 59); n.addChild(e) }
    for k in 0..<3 { let bt = SKShapeNode(circleOfRadius: 1.3); bt.fillColor = coal; bt.strokeColor = .clear; bt.position = CGPoint(x: 0, y: 33 + CGFloat(k) * 5 - 2); n.addChild(bt) }
    let nose = SKShapeNode(); let p = CGMutablePath(); p.move(to: CGPoint(x: 0, y: 57)); p.addLine(to: CGPoint(x: 9, y: 55.5)); p.addLine(to: CGPoint(x: 0, y: 54)); p.closeSubpath()
    nose.path = p; nose.fillColor = NSColor(calibratedRed: 1, green: 0.48, blue: 0.1, alpha: 1); nose.strokeColor = .clear; n.addChild(nose)
    let scarfColors = [NSColor(calibratedRed: 0.85, green: 0.2, blue: 0.22, alpha: 1), NSColor(calibratedRed: 0.16, green: 0.6, blue: 0.32, alpha: 1), NSColor(calibratedRed: 0.22, green: 0.42, blue: 0.86, alpha: 1)]
    let sc = scarfColors[i % scarfColors.count]
    let scarf = SKShapeNode(rect: CGRect(x: -10, y: 47, width: 20, height: 4), cornerRadius: 2); scarf.fillColor = sc; scarf.strokeColor = .clear; n.addChild(scarf)
    let tail = SKShapeNode(rect: CGRect(x: 3, y: 38, width: 4, height: 10), cornerRadius: 2); tail.fillColor = sc; tail.strokeColor = .clear; n.addChild(tail)
    let brim = SKShapeNode(rect: CGRect(x: -9, y: 63, width: 18, height: 3)); brim.fillColor = coal; brim.strokeColor = .clear; n.addChild(brim)
    let hat = SKShapeNode(rect: CGRect(x: -6, y: 65, width: 12, height: 11)); hat.fillColor = coal; hat.strokeColor = .clear; n.addChild(hat)
    for s in [-1.0, 1.0] { let a = SKShapeNode(); let ap = CGMutablePath(); ap.move(to: CGPoint(x: s * 9, y: 40)); ap.addLine(to: CGPoint(x: s * 24, y: 50)); a.path = ap; a.strokeColor = NSColor(calibratedRed: 0.35, green: 0.22, blue: 0.13, alpha: 1); a.lineWidth = 1.8; n.addChild(a) }
    return outer
}

func makeTractor() -> (SKNode, [SKNode], SKShapeNode) {
    let n = SKNode()
    func box(_ r: CGRect, _ c: NSColor, _ rad: CGFloat = 2) { let b = SKShapeNode(rect: r, cornerRadius: rad); b.fillColor = c; b.strokeColor = NSColor(calibratedWhite: 0.1, alpha: 0.6); b.lineWidth = 1; n.addChild(b) }
    let red = NSColor(calibratedRed: 0.86, green: 0.22, blue: 0.18, alpha: 1)
    box(CGRect(x: -24, y: 8, width: 40, height: 13), red, 3)                                    // body
    box(CGRect(x: -20, y: 21, width: 17, height: 17), red, 2)                                   // cab
    box(CGRect(x: -17, y: 24, width: 11, height: 10), NSColor(calibratedRed: 0.62, green: 0.84, blue: 1, alpha: 1), 1)   // window
    box(CGRect(x: -22, y: 37, width: 21, height: 3), NSColor(calibratedWhite: 0.15, alpha: 1), 1)                          // roof
    box(CGRect(x: 6, y: 21, width: 3, height: 10), NSColor(calibratedWhite: 0.2, alpha: 1), 1)                             // exhaust
    let blade = SKShapeNode(); let bp = CGMutablePath(); bp.move(to: CGPoint(x: 17, y: 4)); bp.addLine(to: CGPoint(x: 29, y: 1)); bp.addLine(to: CGPoint(x: 31, y: 19)); bp.addLine(to: CGPoint(x: 19, y: 17)); bp.closeSubpath()
    blade.path = bp; blade.fillColor = NSColor(calibratedRed: 1, green: 0.78, blue: 0.15, alpha: 1); blade.strokeColor = NSColor(calibratedWhite: 0.15, alpha: 0.7); n.addChild(blade)
    var wheels: [SKNode] = []
    for (x, r) in [(-13.0, 9.5), (9.0, 6.5)] { let w = SKNode(); w.position = CGPoint(x: x, y: r); n.addChild(w)
        let t = SKShapeNode(circleOfRadius: r); t.fillColor = NSColor(calibratedWhite: 0.12, alpha: 1); t.strokeColor = .clear; w.addChild(t)
        let hub = SKShapeNode(circleOfRadius: r * 0.45); hub.fillColor = NSColor(calibratedRed: 1, green: 0.78, blue: 0.15, alpha: 1); hub.strokeColor = .clear; w.addChild(hub)
        let sp = SKShapeNode(rect: CGRect(x: -r * 0.8, y: -0.8, width: r * 1.6, height: 1.6)); sp.fillColor = NSColor(calibratedWhite: 0.35, alpha: 1); sp.strokeColor = .clear; w.addChild(sp)
        wheels.append(w) }
    let beacon = SKShapeNode(circleOfRadius: 2.6); beacon.position = CGPoint(x: -11, y: 42); beacon.fillColor = NSColor(calibratedRed: 1, green: 0.6, blue: 0.1, alpha: 1); beacon.strokeColor = .clear; n.addChild(beacon)
    return (n, wheels, beacon)
}

final class SnowScene: SKScene {
    var screenFrame: CGRect = .zero
    struct Flake { let node: SKSpriteNode; let speed: CGFloat; let ph: CGFloat }
    var flakes: [Flake] = []
    var wins: [Win] = []
    var piles: [Int: Pile] = [:]
    var pileNodes: [Int: SKShapeNode] = [:]
    var clumps: [Clump] = []
    var snowmen: [Snowman] = []
    var lastCheck: TimeInterval = 0, lastT: TimeInterval = 0, sig = ""
    var dirty = Set<Int>()
    var snowOn = true, snowmenOn = true, heavy = false, tractorOn = true
    var ground: [CGFloat] = []; let groundNode = SKShapeNode()
    var tractor = SKNode(), wheels: [SKNode] = [], beacon = SKShapeNode(), tx: CGFloat = 60, dir: CGFloat = 1
    var berm: CGFloat = 0, pauseT: CGFloat = 0, puffT: CGFloat = 0, sprayAcc: CGFloat = 0, spawnT: CGFloat = 1.0
    let bermNode = SKShapeNode()
    let tex = circleTexture(16), ballTex = ballTexture(32)
    var sx: CGFloat { screenFrame.minX }
    var sy: CGFloat { screenFrame.minY }

    override func didMove(to view: SKView) {
        backgroundColor = .clear
        for _ in 0..<520 { let n = SKSpriteNode(texture: tex); n.isHidden = true; addChild(n); flakes.append(Flake(node: n, speed: .random(in: 30...85), ph: .random(in: 0...6.28))) }
        for f in flakes { reset(f, anywhere: true) }
        ground = (0..<(Int(size.width / bucketW) + 2)).map { (i: Int) -> CGFloat in 4 + 1.5 * sin(CGFloat(i) * 0.07) + 1 * sin(CGFloat(i) * 0.23) }
        groundNode.fillColor = snowWhite; groundNode.strokeColor = snowEdge; groundNode.zPosition = 3; addChild(groundNode)
        bermNode.fillColor = snowWhite; bermNode.strokeColor = snowEdge; bermNode.lineWidth = 1; bermNode.zPosition = 4.6; addChild(bermNode)
        let tr = makeTractor(); tractor = tr.0; wheels = tr.1; beacon = tr.2; tractor.zPosition = 4; tractor.setScale(1.3); addChild(tractor)
        for i in 0..<5 { let s = makeSnowman(i); s.isHidden = true; s.zPosition = 5; addChild(s); snowmen.append(Snowman(s)) }
    }
    func reset(_ f: Flake, anywhere: Bool = false) {
        let d = CGFloat.random(in: 3...9); f.node.size = CGSize(width: d, height: d); f.node.alpha = .random(in: 0.6...0.95)
        f.node.position = CGPoint(x: .random(in: 0...size.width), y: anywhere ? .random(in: 0...size.height) : size.height + .random(in: 0...60))
    }
    func gb(_ x: CGFloat) -> Int { min(ground.count - 1, max(0, Int(x / bucketW))) }
    func groundAt(_ x: CGFloat) -> CGFloat { ground[gb(x)] }
    func winIndex(_ id: Int) -> Int? { wins.firstIndex { $0.id == id } }
    // is a global point not covered by any window in front of window #i?
    func visible(_ p: CGPoint, index i: Int) -> Bool {
        for j in 0..<i where wins[j].rect.insetBy(dx: -1, dy: -1).contains(p) { return false }
        return true
    }
    // something falling at scene-x `x` from y0 to y1: which snow surface did it hit? (id nil = the ground)
    func landing(_ x: CGFloat, _ y0: CGFloat, _ y1: CGFloat, skip: Int?) -> Hit? {
        let gx = x + sx
        var best: Hit? = nil
        for (wi, w) in wins.enumerated() where gx >= w.rect.minX && gx < w.rect.maxX && w.id != skip {
            guard let pile = piles[w.id] else { continue }
            let b = min(pile.h.count - 1, max(0, Int((gx - w.rect.minX) / bucketW)))
            let surf = w.rect.maxY + pile.h[b] - sy
            if y0 >= surf && y1 < surf && (best == nil || surf > best!.y) && visible(CGPoint(x: gx, y: w.rect.maxY + 1), index: wi) { best = (id: Optional(w.id), b: b, y: surf) }
        }
        if best != nil { return best }
        let g = gb(x)
        if y1 < ground[g] + 1 { return (id: nil, b: g, y: ground[g]) }
        return nil
    }

    // ── windows ──
    func refreshWindows() {
        let now = fetchWindows()
        var byId: [Int: Win] = [:]
        for w in now { byId[w.id] = w }
        for (id, p) in piles {
            guard let w = byId[id] else { dropPile(id); continue }
            if w.rect == p.rect { continue }
            if w.rect.minX == p.rect.minX && w.rect.maxY == p.rect.maxY {
                // only resized from the bottom/right: the snow on top stays, what's past the new right edge falls
                let n = max(1, Int(w.rect.width / bucketW))
                if n < p.h.count { spawnClumps(p, n..<p.h.count, wi: winIndex(id), src: nil); p.h.removeLast(p.h.count - n) }
                else if n > p.h.count { p.h += Array(repeating: 0, count: n - p.h.count) }
                p.rect = w.rect; dirty.insert(id)
            } else { dropPile(id) }
        }
        for w in now where piles[w.id] == nil { piles[w.id] = Pile(w.rect) }
        let s = now.map { "\($0.id):\(Int($0.rect.minX)),\(Int($0.rect.minY)),\(Int($0.rect.width)),\(Int($0.rect.height))" }.joined(separator: "|")
        if s != sig { sig = s; dirty = Set(piles.keys) }
        wins = now
    }
    // the window moved / closed: its whole snow pile breaks into clumps that fall down
    func dropPile(_ id: Int) {
        if let p = piles[id] { spawnClumps(p, 0..<p.h.count, wi: winIndex(id), src: id) }
        pileNodes[id]?.removeFromParent(); pileNodes[id] = nil; piles[id] = nil
    }
    func spawnClumps(_ p: Pile, _ range: Range<Int>, wi: Int?, src: Int?) {
        var i = range.lowerBound
        while i < range.upperBound {
            let j = min(range.upperBound, i + Int.random(in: 2...4))
            var amt: CGFloat = 0, top: CGFloat = 0
            for k in i..<j { amt += p.h[k]; top = max(top, p.h[k]) }
            let gx = p.rect.minX + CGFloat(i + j) / 2 * bucketW
            let seen = wi.map { visible(CGPoint(x: gx, y: p.rect.maxY + 1), index: $0) } ?? true
            if amt > 1 && seen {
                spawnClump(CGPoint(x: gx - sx, y: p.rect.maxY - sy + top * 0.5), amt, CGVector(dx: CGFloat.random(in: -30...30), dy: CGFloat.random(in: 0...50)), src: src)
            }
            i = j
        }
    }
    func spawnClump(_ at: CGPoint, _ amt: CGFloat, _ v: CGVector, src: Int?) {
        guard at.x > -20, at.x < size.width + 20, at.y > -20, at.y < size.height + 40, clumps.count < 800 else { return }
        let r = min(16, max(2.5, sqrt(amt * bucketW / .pi)))
        let n = SKSpriteNode(texture: ballTex); n.size = CGSize(width: r * 2, height: r * 2); n.position = at; n.zPosition = 6; addChild(n)
        clumps.append(Clump(n, at, v, amt, r, src))
    }
    // snow settles into soft mounds and slides off the window edges onto whatever is below
    func relax() {
        for (id, p) in piles {
            let n = p.h.count
            guard n > 2, let wi = winIndex(id) else { continue }
            var changed = false
            for i in 0..<(n - 1) {
                let d = p.h[i] - p.h[i + 1]
                if abs(d) > 3 { let sg: CGFloat = d > 0 ? 1 : -1; let m = (abs(d) - 3) * 0.3 * sg; p.h[i] -= m; p.h[i + 1] += m; changed = true }
            }
            for side in 0..<2 {
                let e = side == 0 ? 0 : n - 1
                guard p.h[e] > 6 else { continue }
                let m = (p.h[e] - 6) * 0.5; p.h[e] -= m; p.spill[side] += m; changed = true
                if p.spill[side] > 4 {
                    let sgn: CGFloat = side == 0 ? -1 : 1
                    let edgeX = side == 0 ? p.rect.minX + 2 : p.rect.maxX - 2
                    if visible(CGPoint(x: edgeX, y: p.rect.maxY + 1), index: wi) {
                        spawnClump(CGPoint(x: edgeX + sgn * 6 - sx, y: p.rect.maxY - sy + 4), p.spill[side], CGVector(dx: sgn * CGFloat.random(in: 8...30), dy: 0), src: id)
                    }
                    p.spill[side] = 0
                }
            }
            if changed { dirty.insert(id) }
        }
    }
    func redraw(_ id: Int) {
        guard let p = piles[id], let wi = winIndex(id) else { pileNodes[id]?.removeFromParent(); pileNodes[id] = nil; return }
        let path = CGMutablePath(); let top = p.rect.maxY - sy; var open = false
        for (b, h) in p.h.enumerated() {
            let gx = p.rect.minX + CGFloat(b) * bucketW + bucketW / 2
            let ok = h > 0.4 && visible(CGPoint(x: gx, y: p.rect.maxY + 1), index: wi)
            let x = gx - sx
            if ok { if !open { path.move(to: CGPoint(x: x - bucketW / 2, y: top)); open = true }; path.addLine(to: CGPoint(x: x, y: top + h)) }
            else if open { path.addLine(to: CGPoint(x: x - bucketW / 2, y: top)); path.closeSubpath(); open = false }
        }
        if open { path.addLine(to: CGPoint(x: p.rect.maxX - sx, y: top)); path.closeSubpath() }
        let n = pileNodes[id] ?? { let s = SKShapeNode(); s.fillColor = snowWhite; s.strokeColor = snowEdge; s.lineWidth = 1; s.zPosition = 2; self.addChild(s); self.pileNodes[id] = s; return s }()
        n.path = path
    }

    // ── little effects ──
    func pop(_ p: CGPoint, _ count: Int, _ s: CGFloat, dir d: CGFloat = 0) {
        for _ in 0..<count {
            let n = SKSpriteNode(texture: ballTex); let sz = CGFloat.random(in: 2...4.5) * s
            n.size = CGSize(width: sz, height: sz); n.position = p; n.zPosition = 6; addChild(n)
            let dx = d == 0 ? CGFloat.random(in: -30...30) * s : d * CGFloat.random(in: 10...45) * s
            let up = CGFloat.random(in: 8...28) * s
            let a1 = SKAction.moveBy(x: dx * 0.6, y: up, duration: 0.22); a1.timingMode = .easeOut
            let a2 = SKAction.moveBy(x: dx * 0.4, y: -up - 6, duration: 0.25); a2.timingMode = .easeIn
            n.run(.sequence([.group([.sequence([a1, a2]), .sequence([.wait(forDuration: 0.32), .fadeOut(withDuration: 0.15)])]), .removeFromParent()]))
        }
    }
    func exhaustPuff() {
        let s = SKSpriteNode(texture: tex); s.size = CGSize(width: 7, height: 7); s.color = NSColor(calibratedWhite: 0.55, alpha: 1); s.colorBlendFactor = 1; s.alpha = 0.55
        s.position = CGPoint(x: tx + dir * 7.5 * 1.3, y: tractor.position.y + 32 * 1.3); s.zPosition = 3.9; addChild(s)
        s.run(.sequence([.group([.moveBy(x: -dir * 14, y: 26, duration: 1.1), .scale(to: 2.6, duration: 1.1), .fadeOut(withDuration: 1.1)]), .removeFromParent()]))
    }
    func bermDims() -> (h: CGFloat, w: CGFloat) {
        let a = berm * bucketW; let h = min(22, sqrt(a / 1.4))
        return (h, max(6, min(120, a / max(1, 0.62 * h))))
    }
    func drawBerm(_ nf: CGFloat) {
        guard berm >= 1 else { bermNode.path = nil; return }
        let (h, w) = bermDims()
        let p = CGMutablePath(); let x0 = nf - dir * 3
        p.move(to: CGPoint(x: x0, y: -2))
        for i in 0...18 {
            let u = CGFloat(i) / 18, x = x0 + dir * u * (w + 3)
            let y = groundAt(x) + h * pow(max(0, 1 - u * u), 0.7) + 1.6 * sin(u * 19 + CGFloat(i)) * (1 - u)
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.addLine(to: CGPoint(x: x0 + dir * (w + 3), y: -2)); p.closeSubpath()
        bermNode.path = p
    }

    // ── snowmen ──
    func placeSnowman(_ s: Snowman) -> Bool {
        for (wi, w) in wins.enumerated() where wi < 5 && w.rect.width > 300 {
            for off in [CGFloat(70), w.rect.width - 70, w.rect.width * 0.5] {
                let gx = w.rect.minX + off
                guard screenFrame.contains(CGPoint(x: gx, y: w.rect.maxY - 2)), w.rect.maxY + 100 < screenFrame.maxY,
                      visible(CGPoint(x: gx, y: w.rect.maxY + 1), index: wi), visible(CGPoint(x: gx, y: w.rect.maxY + 60), index: wi) else { continue }
                if snowmen.contains(where: { $0 !== s && $0.st == .standing && $0.win == w.id && abs($0.off - off) < 60 }) { continue }
                s.st = .standing; s.win = w.id; s.rect = w.rect; s.off = off; s.timer = 0; s.skip = nil
                let nd = s.node; nd.removeAllActions(); nd.isHidden = false; nd.alpha = 1; nd.zRotation = 0; nd.zPosition = 5; nd.setScale(0.05)
                nd.run(.sequence([.scale(to: 1.12, duration: 0.32), .scale(to: 1, duration: 0.12)]))
                return true
            }
        }
        return false
    }
    func knock(_ s: Snowman) {
        let sg: CGFloat = Bool.random() ? 1 : -1
        s.st = .falling; s.skip = s.win
        s.v = CGVector(dx: CGFloat.random(in: -60...60), dy: CGFloat.random(in: 60...160)); s.spin = sg * CGFloat.random(in: 2...4.5)
        s.node.removeAllActions(); s.node.setScale(1); s.node.alpha = 1; s.node.isHidden = false; s.node.zPosition = 6
    }
    func land(_ s: Snowman, _ hit: Hit) {
        // the snowman smashes into a bunch of snow wherever it lands
        let nd = s.node, at = CGPoint(x: nd.position.x, y: hit.y)
        s.st = .idle; s.skip = nil; nd.removeAllActions(); nd.isHidden = true; nd.zRotation = 0
        if let id = hit.id { if let pile = piles[id] { deposit(&pile.h, hit.b, 30, 6, maxPile + 4); dirty.insert(id) } }
        else { deposit(&ground, hit.b, 30, 6, groundCap + 6) }
        pop(at, 18, 1.5)
        for _ in 0..<7 {
            spawnClump(CGPoint(x: at.x + CGFloat.random(in: -10...10), y: at.y + CGFloat.random(in: 6...22)), CGFloat.random(in: 3...7),
                       CGVector(dx: CGFloat.random(in: -110...110), dy: CGFloat.random(in: 80...220)), src: nil)
        }
    }

    override func update(_ t: TimeInterval) {
        let dt = CGFloat(min(0.05, lastT == 0 ? 0.016 : t - lastT)); lastT = t
        if t - lastCheck > 0.1 { lastCheck = t; refreshWindows(); relax() }

        // falling flakes
        let active = snowOn ? (heavy ? flakes.count : flakes.count * 30 / 100) : 0
        for (i, f) in flakes.enumerated() {
            let n = f.node
            if i >= active { n.isHidden = true; continue }
            if n.isHidden { n.isHidden = false; reset(f) }
            let old = n.position
            var p = old; p.y -= f.speed * (heavy ? 1.3 : 1) * dt; p.x += 22 * sin(CGFloat(t) * 1.2 + f.ph) * dt
            if let hit = landing(p.x, old.y, p.y, skip: nil) {
                let k = n.size.width / 6 * 2.6
                if let id = hit.id { if let pile = piles[id] { deposit(&pile.h, hit.b, k, 2, maxPile); dirty.insert(id) } }
                else { deposit(&ground, hit.b, k * 0.8, 3, groundCap) }
                reset(f)
            } else if p.y < -10 { reset(f) }
            else {
                if p.x < -10 { p.x += size.width + 20 } else if p.x > size.width + 10 { p.x -= size.width + 20 }
                n.position = p
            }
        }

        // falling snow clumps (from moved/closed windows and window edges)
        var keep: [Clump] = []
        for c in clumps {
            c.v.dy -= 1000 * dt
            let y0 = c.p.y - c.r * 0.5
            c.p.x += c.v.dx * dt; c.p.y += c.v.dy * dt
            if let hit = landing(c.p.x, y0, c.p.y - c.r * 0.5, skip: c.src) {
                let rad = max(1, Int(c.r / bucketW) + 1)
                if let id = hit.id { if let pile = piles[id] { deposit(&pile.h, hit.b, c.amt, rad, maxPile); dirty.insert(id) } }
                else { deposit(&ground, hit.b, c.amt * 0.6, rad + 2, groundCap + 4) }
                if c.r > 5 { pop(CGPoint(x: c.p.x, y: hit.y), 3, 0.7) }
                c.node.removeFromParent()
            } else if c.p.y < -40 || c.p.x < -40 || c.p.x > size.width + 40 { c.node.removeFromParent() }
            else { c.node.position = c.p; keep.append(c) }
        }
        clumps = keep

        // snowmen
        spawnT -= dt
        if !snowmenOn {
            for s in snowmen where s.st != .idle { s.st = .idle; s.node.removeAllActions(); s.node.isHidden = true }
        } else if spawnT <= 0 {
            spawnT = 2.5
            if snowmen.filter({ $0.st == .standing }).count < 2, let s = snowmen.first(where: { $0.st == .idle }) { _ = placeSnowman(s) }
        }
        for s in snowmen {
            let nd = s.node
            switch s.st {
            case .idle:
                nd.isHidden = true
            case .standing:
                guard let wi = winIndex(s.win) else { knock(s); continue }
                let w = wins[wi]
                if w.rect.minX != s.rect.minX || w.rect.maxY != s.rect.maxY || s.off > w.rect.width - 8 { knock(s); continue }
                let gx = w.rect.minX + s.off
                let seen = visible(CGPoint(x: gx, y: w.rect.maxY + 1), index: wi)
                nd.isHidden = !seen
                s.timer = seen ? 0 : s.timer + dt
                if s.timer > 3 { s.st = .idle; nd.isHidden = true; continue }
                var h: CGFloat = 0
                if let p = piles[s.win] { let b = Int(s.off / bucketW); if b >= 0 && b < p.h.count { h = p.h[b] } }
                nd.position = CGPoint(x: gx - sx, y: w.rect.maxY - sy + max(0, h - 3) + 34)
            case .falling:
                s.v.dy -= 1000 * dt
                let y0 = nd.position.y - 28
                nd.position.x += s.v.dx * dt; nd.position.y += s.v.dy * dt; nd.zRotation += s.spin * dt
                if let hit = landing(nd.position.x, y0, nd.position.y - 28, skip: s.skip) { land(s, hit) }
                else if nd.position.y < -120 { s.st = .idle; nd.isHidden = true }
            case .buried:
                s.timer += dt
                if s.timer > 45 { s.st = .idle; nd.run(.sequence([.fadeOut(withDuration: 1), .hide()])) }
            case .plowed:
                s.timer += dt
                nd.position.x = tx + dir * 52; nd.alpha = max(0, 1 - s.timer); nd.setScale(max(0.2, 1 - s.timer * 0.6))
                if s.timer >= 1 { s.st = .idle; nd.isHidden = true; nd.setScale(1); nd.alpha = 1; berm += 60 }
            }
        }

        // the snow tractor: scoops the ground snow into a heap in front of its blade and dumps it at the edge
        tractor.isHidden = !tractorOn; bermNode.isHidden = !tractorOn
        if tractorOn {
            if pauseT > 0 { pauseT -= dt } else { tx += dir * 40 * dt; for w in wheels { w.zRotation -= 6 * dt } }
            let nf = tx + dir * 40
            var intake: CGFloat = 0
            var x = min(tx, nf)
            while x <= max(tx, nf) {
                let b = Int(x / bucketW)
                if b >= 0 && b < ground.count && ground[b] > 0.6 { intake += ground[b] - 0.6; ground[b] = 0.6 }
                x += bucketW
            }
            berm = min(250, berm + intake)
            sprayAcc = min(6, sprayAcc + intake)
            var k = 0
            while sprayAcc > 1.5 && k < 3 { sprayAcc -= 1.5; k += 1; pop(CGPoint(x: nf + dir * 4, y: groundAt(nf) + bermDims().h * 0.7), 1, 1, dir: dir) }
            for s in snowmen where s.st == .buried && (s.node.position.x - tx) * dir > 0 && abs(s.node.position.x - nf) < 22 {
                s.st = .plowed; s.timer = 0; s.node.removeAllActions(); s.node.zPosition = 4.7
            }
            if (dir > 0 && nf >= size.width - 2) || (dir < 0 && nf <= 2) {
                let eb = gb(nf)
                if berm > 1 { deposit(&ground, eb, berm, 9, 30); pop(CGPoint(x: nf, y: 24), 10, 1.4) }
                berm = 0; dir = -dir; pauseT = 0.8
            }
            tractor.xScale = 1.3 * dir
            tractor.position = CGPoint(x: tx, y: groundAt(tx) * 0.5 + 0.5 + (pauseT > 0 ? 0 : 0.8 * abs(sin(CGFloat(t) * 9))))
            beacon.alpha = sin(CGFloat(t) * 7) > 0 ? 1 : 0.25
            puffT -= dt; if puffT <= 0 { puffT = 0.16; exhaustPuff() }
            drawBerm(tx + dir * 40)
        }

        for i in 0..<(ground.count - 1) {
            let d = ground[i] - ground[i + 1]
            if abs(d) > 1.2 { let sg: CGFloat = d > 0 ? 1 : -1; let m = (abs(d) - 1.2) * 0.35 * sg; ground[i] -= m; ground[i + 1] += m }
        }
        for id in dirty { redraw(id) }; dirty.removeAll()
        let gp = CGMutablePath(); gp.move(to: CGPoint(x: 0, y: -2))
        for (b, h) in ground.enumerated() { gp.addLine(to: CGPoint(x: CGFloat(b) * bucketW, y: h)) }
        gp.addLine(to: CGPoint(x: size.width + 8, y: -2)); gp.closeSubpath(); groundNode.path = gp
    }
    func clearAll() {
        for (_, n) in pileNodes { n.removeFromParent() }
        pileNodes.removeAll(); piles.removeAll()
        for c in clumps { c.node.removeFromParent() }
        clumps.removeAll()
        ground = ground.map { _ in 0 }; berm = 0
    }
}

final class Overlay: NSWindow { override var canBecomeKey: Bool { false }; override var canBecomeMain: Bool { false } }

final class AppDelegate: NSObject, NSApplicationDelegate {
    var overlays: [Overlay] = []; var scenes: [SnowScene] = []
    var item: NSStatusItem!
    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        for screen in NSScreen.screens {
            let w = Overlay(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            w.isOpaque = false; w.backgroundColor = .clear; w.hasShadow = false; w.ignoresMouseEvents = true
            w.level = .statusBar; w.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenAuxiliary]
            w.setFrame(screen.frame, display: true)
            let v = SKView(frame: NSRect(origin: .zero, size: screen.frame.size)); v.allowsTransparency = true; v.preferredFramesPerSecond = 60
            let s = SnowScene(size: screen.frame.size); s.scaleMode = .resizeFill; s.screenFrame = screen.frame
            v.presentScene(s); w.contentView = v; w.orderFrontRegardless()
            overlays.append(w); scenes.append(s)
        }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        item.button?.title = "❄︎"
        let m = NSMenu()
        m.addItem(withTitle: "Snow", action: #selector(toggleSnow(_:)), keyEquivalent: "").state = .on
        m.addItem(withTitle: "Heavy snow", action: #selector(toggleHeavy(_:)), keyEquivalent: "")
        m.addItem(withTitle: "Snowmen", action: #selector(toggleSnowmen(_:)), keyEquivalent: "").state = .on
        m.addItem(withTitle: "Snow tractor", action: #selector(toggleTractor(_:)), keyEquivalent: "").state = .on
        m.addItem(.separator())
        m.addItem(withTitle: "Shake snow off windows", action: #selector(dropAll), keyEquivalent: "")
        m.addItem(withTitle: "Knock snowmen down", action: #selector(knockAll), keyEquivalent: "")
        m.addItem(withTitle: "Clear all snow", action: #selector(clearAll), keyEquivalent: "")
        m.addItem(withTitle: "Set winter wallpaper", action: #selector(setWallpaper), keyEquivalent: "")
        m.addItem(.separator())
        m.addItem(withTitle: "Quit SnowDesk", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        for i in m.items where i.action != #selector(NSApplication.terminate(_:)) { i.target = self }
        item.menu = m
    }
    @objc func toggleSnow(_ s: NSMenuItem) { s.state = s.state == .on ? .off : .on; scenes.forEach { $0.snowOn = s.state == .on } }
    @objc func toggleHeavy(_ s: NSMenuItem) { s.state = s.state == .on ? .off : .on; scenes.forEach { $0.heavy = s.state == .on } }
    @objc func toggleSnowmen(_ s: NSMenuItem) { s.state = s.state == .on ? .off : .on; scenes.forEach { $0.snowmenOn = s.state == .on } }
    @objc func toggleTractor(_ s: NSMenuItem) { s.state = s.state == .on ? .off : .on; scenes.forEach { $0.tractorOn = s.state == .on } }
    @objc func dropAll() { for sc in scenes { for id in Array(sc.piles.keys) { sc.dropPile(id) } } }
    @objc func knockAll() { for sc in scenes { for s in sc.snowmen where s.st == .standing { sc.knock(s) } } }
    @objc func clearAll() { scenes.forEach { $0.clearAll() } }
    @objc func setWallpaper() {
        // the wallpaper ships inside the app; copy it somewhere permanent, then set it on every screen
        guard let src = Bundle.main.url(forResource: "wallpaper", withExtension: "png") else { return }
        let fm = FileManager.default
        let dir = fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/SnowDesk")
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let dst = dir.appendingPathComponent("wallpaper.png")
        try? fm.removeItem(at: dst); try? fm.copyItem(at: src, to: dst)
        for s in NSScreen.screens { try? NSWorkspace.shared.setDesktopImageURL(dst, for: s, options: [:]) }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
