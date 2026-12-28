import ServiceManagement
import SwiftUI

extension App {
  func menu() {
    let m = NSMenu()
    func add(_ title: String, _ action: Selector, _ checked: Bool = false) {
      let item = m.addItem(withTitle: title, action: action, keyEquivalent: "")
      item.target = self
      item.state = checked ? .on : .off
    }
    add("设置…", #selector(openSettings))
    m.items.first?.keyEquivalent = ","
    add(paused ? "恢复猫猫光标" : "暂停并恢复系统光标", #selector(toggle))
    if remote.active { m.addItem(withTitle: "远程输入 · 已保留系统指针", action: nil, keyEquivalent: "") }
    m.addItem(.separator())
    add("低占用模式（60 帧）", #selector(togglePower), lowPower)
    add("动物音效", #selector(toggleSounds), soundEnabled)
    add("登录时启动", #selector(toggleLogin), SMAppService.mainApp.status == .enabled)
    m.addItem(.separator())
    for (index, animal) in Pet.all.enumerated() {
      add(animal.title, #selector(selectPet(_:)), animal.key == pet.key)
      m.items.last?.tag = index
    }
    m.addItem(.separator())
    add("退出猫猫光标", #selector(quit))
    status.menu = m
  }

  @objc func selectPet(_ sender: NSMenuItem) {
    defaults.set(Pet.all[sender.tag].key, forKey: "coat")
    sounds.stop()
    apply()
  }
  @objc func togglePower() {
    defaults.set(!lowPower, forKey: "lowPower")
    apply()
  }
  @objc func toggleSounds() {
    defaults.set(!soundEnabled, forKey: "sounds")
    apply()
  }
  @objc func toggleLogin() {
    let service = SMAppService.mainApp
    do {
      switch service.status {
      case .enabled: try service.unregister()
      case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
      default:
        try service.register()
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
      }
    } catch {
      NSAlert(error: error).runModal()
    }
    menu()
    refreshSettings()
  }

  @objc func openSettings() {
    if settings == nil {
      let window = NSWindow(
        contentRect: NSRect(x: 0, y: 0, width: 460, height: 640),
        styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
      window.title = "猫猫光标设置"
      window.isReleasedWhenClosed = false
      window.center()
      settings = window
    }
    refreshSettings()
    settings?.makeKeyAndOrderFront(nil)
    NSApp.activate(ignoringOtherApps: true)
  }

  func refreshSettings() {
    guard let settings else { return }
    settings.contentView = NSHostingView(
      rootView: Preferences(
        app: self, paused: paused,
        login: SMAppService.mainApp.status))
  }

  func applicationDidBecomeActive(_ notification: Notification) {
    if settings?.isVisible == true {
      refreshSettings()
      menu()
    }
  }
}

struct Preferences: View {
  let app: App
  let paused: Bool
  let login: SMAppService.Status
  @AppStorage("coat") var coat = "black"
  @AppStorage("scale") var size = 0.78
  @AppStorage("opacity") var opacity = 1.0
  @AppStorage("pointer") var pointer = Pointer.laser.rawValue
  @AppStorage("showIcon") var showIcon = true
  @AppStorage("sounds") var sounds = true
  @AppStorage("lowPower") var lowPower = false

  var body: some View {
    VStack(spacing: 0) {
      Form {
        Section("外观") {
          Picker("动物", selection: $coat) {
            ForEach(Pet.all, id: \.key) { Text($0.title).tag($0.key) }
          }
          Picker("大小", selection: $size) {
            Text("小").tag(0.55)
            Text("中").tag(0.78)
            Text("大").tag(1.16)
          }.pickerStyle(.segmented)
          LabeledContent("动物不透明度") {
            Slider(value: $opacity, in: 0.1...1).frame(width: 162)
            Text(opacity, format: .percent.precision(.fractionLength(0))).monospacedDigit().frame(
              width: 52)
          }
          Picker("指针", selection: $pointer) {
            ForEach(Pointer.allCases, id: \.rawValue) { Text($0.rawValue).tag($0.rawValue) }
          }
        }
        Section("互动与性能") {
          Toggle("动物音效", isOn: $sounds)
          Toggle("低占用模式（60 帧）", isOn: $lowPower)
          Text("睡着后降至 10 帧，移动鼠标立即恢复。").font(.callout).foregroundStyle(.secondary)
        }
        Section("启动与菜单栏") {
          if login == .requiresApproval {
            Button("前往系统设置批准登录项…") { SMAppService.openSystemSettingsLoginItems() }
          } else {
            Toggle(
              "登录时启动", isOn: Binding(get: { login == .enabled }, set: { _ in app.toggleLogin() }))
          }
          Toggle("在菜单栏显示猫咪图标", isOn: $showIcon)
          Text("隐藏图标后，再次打开「猫猫光标」即可返回设置。").font(.callout).foregroundStyle(.secondary)
        }
      }.formStyle(.grouped)
      Divider()
      HStack {
        Button("退出猫猫光标") { app.quit() }
        Spacer()
        Button(paused ? "恢复猫猫光标" : "暂停并恢复系统光标") { app.toggle() }
      }.padding()
    }.frame(width: 460, height: 640)
      .onChange(of: coat) {
        app.sounds.stop()
        app.apply()
      }
      .onChange(of: size) { app.apply() }
      .onChange(of: opacity) { app.apply() }
      .onChange(of: pointer) { app.apply() }
      .onChange(of: showIcon) { app.apply() }
      .onChange(of: sounds) { app.apply() }
      .onChange(of: lowPower) { app.apply() }
  }
}
