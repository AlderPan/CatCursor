import Cocoa
import ServiceManagement
import SwiftUI

extension App {
  func selfTest() {
    clock?.isPaused = true
    guard ball.alphaValue == panel.alphaValue, dot.alphaValue == 1 else { exit(1) }
    print("pet and yarn opacity", panel.alphaValue)
    guard updateTimer == nil, !checkingUpdate else { exit(1) }
    let next = Release(tag_name: "v1.10.0", draft: false, prerelease: false)
    guard
      next.newerURL(than: "1.9.9")?.absoluteString
        == "https://github.com/SpaceX-Vision/CatCursor/releases/tag/v1.10.0",
      next.newerURL(than: "1.10.0") == nil, next.newerURL(than: "2.0.0") == nil,
      Release(tag_name: "v2.0.0", draft: true, prerelease: false).newerURL(than: "1.0.0") == nil,
      Release(tag_name: "v2.0.0", draft: false, prerelease: true).newerURL(than: "1.0.0") == nil,
      Release(tag_name: "v2.0.0/other", draft: false, prerelease: false).newerURL(than: "1.0.0")
        == nil
    else { exit(1) }
    let english = defaults.string(forKey: "language") == "en"
    guard status.menu?.items.first?.title == (english ? "Settings…" : "设置…"),
      Pet.all[0].title == (english ? "Black Cat" : "黑猫"),
      Pointer.laser.title == (english ? "Laser Dot" : "激光红点")
    else { exit(1) }
    print("menu and update checks OK", english ? "en" : "zh-Hans")
    let model = Preferences(app: self, paused: false, login: SMAppService.mainApp.status)
    let host = NSHostingView(rootView: model)
    host.frame = CGRect(origin: .zero, size: host.fittingSize)
    host.layoutSubtreeIfNeeded()
    guard host.frame.width >= 450, host.frame.height >= 500 else { exit(1) }
    if let folder = ProcessInfo.processInfo.environment["CAT_TEST_IMAGES"],
      let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds)
    {
      host.cacheDisplay(in: host.bounds, to: rep)
      try? rep.representation(using: .png, properties: [:])?.write(
        to:
          URL(fileURLWithPath: folder).appendingPathComponent("Preferences.png"))
    }
    var t = 0.0
    do {
      for pet in Pet.all {
        motion.reset()
        var didSleep = false
        var didTurn = false
        var didDrag = false
        for i in 0..<315 {
          // Keep AppKit responsive during long translated runs on Rosetta.
          if i % 20 == 0 { RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.002)) }
          let x = i < 34 ? 400 + 20 * sin(Double(i) * .pi / 6) : 400
          let command = [100: "up", 115: "down", 130: "drag", 145: "drop"][i] ?? ""
          let (a, b) = try motion.next([
            t, 1.0 / 30, x, 400, 1200, 800, pet.key, 0.78, command, 0, 0,
          ])
          t += 1000 / 30.0
          didSleep = didSleep || a[3] == 1
          didTurn = didTurn || a[4] == 1
          didDrag = didDrag || b.count > 5
          if i == 15 || i == 105 || i == 140 || i == 314 {
            let bitmap = NSBitmapImageRep(
              bitmapDataPlanes: nil, pixelsWide: 300, pixelsHigh: 300,
              bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
              colorSpaceName: .deviceRGB,
              bytesPerRow: 0, bitsPerPixel: 0)!
            let g = NSGraphicsContext(bitmapImageRep: bitmap)!.cgContext
            g.translateBy(x: 0, y: 300)
            g.scaleBy(x: 1, y: -1)
            body.commands = a
            body.render(g)
            wool.commands = b
            wool.render(g)
            if let folder = ProcessInfo.processInfo.environment["CAT_TEST_IMAGES"] {
              try bitmap.representation(using: .png, properties: [:])!.write(
                to:
                  URL(fileURLWithPath: folder).appendingPathComponent("\(pet.key)-\(i).png"))
            }
          }
        }
        print(pet.key, "turn", didTurn, "drag", didDrag, "sleep", didSleep)
        guard didSleep && didTurn && didDrag else { exit(1) }
      }
    } catch {
      print(error)
      exit(1)
    }
    motion.reset()
    drawFrame()
    print(
      "before hiding", panel.isVisible, panel.occlusionState.contains(.visible), dot.isVisible,
      dot.occlusionState.contains(.visible))
    panel.orderOut(nil)
    visibilityChanged()
    print("occlusion fallback", blocked && !hidden)
    guard blocked && !hidden else { exit(1) }
    toggle()
    guard paused && !dot.isVisible && !panel.isVisible else { exit(1) }
    toggle()
    guard !paused && panel.isVisible else { exit(1) }
    print("pause/resume OK")
    testSleep()
  }

  func testSleep() {
    let start = now
    func check() {
      guard now - start < 15 else {
        print("sleep timeout")
        exit(1)
      }
      if !sleeping {
        // AppKit suspends the display link for occluded windows during headless tests.
        if !panel.occlusionState.contains(.visible) { drawFrame() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.04) { check() }
        return
      }
      let baseline = frames
      DispatchQueue.main.asyncAfter(deadline: .now() + 1.05) {
        let count = self.frames - baseline
        print("sleep renders", count, "in 1.05 s")
        guard (9...11).contains(count), self.clock?.isPaused == true else { exit(1) }
        self.mouseActivity()
        print("resume cap", self.clock?.preferredFrameRateRange.maximum ?? 0)
        guard self.clock?.isPaused == false, self.sleepTimer == nil else { exit(1) }
        self.quit()
      }
    }
    check()
  }
}
