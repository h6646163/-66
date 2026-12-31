import CallKit
import SwiftUI
import PhotosUI
import UIKit
import NearbyInteraction
import WatchConnectivity
import AVFoundation

@Observable
class CallSimulator: NSObject, CXProviderDelegate {
    static private let providerConfiguration: CXProviderConfiguration = {
        let c = CXProviderConfiguration()
        c.maximumCallsPerCallGroup = 1
        c.maximumCallGroups = 1
        c.supportsVideo = false
        c.supportedHandleTypes = [.phoneNumber, .emailAddress, .generic]
        c.includesCallsInRecents = true
        return c
    }()
    private let provider = CXProvider(configuration: providerConfiguration)
    override init() { super.init(); provider.setDelegate(self, queue: nil) }
    func providerDidReset(_ provider: CXProvider) {}
    func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        action.fulfill()
        if let name = UserDefaults.standard.string(forKey: "shortcutName"), !name.isEmpty,
           let url = URL(string: "shortcuts://run-shortcut?name=\(name.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? name)") {
            DispatchQueue.main.async { UIApplication.shared.open(url) }
        }
    }
    func provider(_ provider: CXProvider, perform action: CXEndCallAction) { action.fulfill() }
    func simulate(handle: String, type: CXHandle.HandleType, callerName: String?, delay: Int) async throws {
        if delay > 0 { try await Task.sleep(nanoseconds: UInt64(delay) * 1_000_000_000) }
        let update = CXCallUpdate()
        update.remoteHandle = CXHandle(type: type, value: handle)
        update.localizedCallerName = callerName
        update.hasVideo = false
        try await provider.reportNewIncomingCall(with: UUID(), update: update)
    }
}

struct CallView: View {
    @State private var simulator = CallSimulator()
    @State private var handle = "13800138000"
    @State private var callerName = "琪琪"
    @State private var useCustom = true
    @State private var delay = 5
    @State private var type: CXHandle.HandleType = .phoneNumber
    @State private var msg = ""
    @State private var avatar: String = "👩"
    @State private var photoItem: PhotosPickerItem?
    @State private var customAvatar: Image?
    @State private var shortcutName = ""
    @State private var runShortcut = false
    @State private var shakeEnabled = false
    @State private var emergency = false
    var body: some View {
        NavigationStack {
            Form {
                Section("来电显示") {
                    TextField("号码/账号", text: $handle)
                    Picker("类型", selection: $type) {
                        Text("电话").tag(CXHandle.HandleType.phoneNumber)
                        Text("邮箱").tag(CXHandle.HandleType.emailAddress)
                        Text("通用").tag(CXHandle.HandleType.generic)
                    }
                    Toggle("自定义名字", isOn: $useCustom)
                    if useCustom { TextField("名字", text: $callerName) }
                }
                Section("头像") {
                    HStack {
                        ForEach(["👩","👨","👧","🧑"], id: \.self) { e in
                            Text(e).font(.largeTitle).padding(6)
                                .background(avatar == e ? Color.green.opacity(0.3) : Color.clear)
                                .cornerRadius(12)
                                .onTapGesture { avatar = e; customAvatar = nil }
                        }
                        if let customAvatar { customAvatar.resizable().scaledToFill().frame(width:44,height:44).clipShape(Circle()) }
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) { Text("从相册选头像") }
                        .onChange(of: photoItem) { _, item in
                            Task { if let data = try? await item?.loadTransferable(type: Data.self), let ui = UIImage(data: data) { customAvatar = Image(uiImage: ui) } }
                        }
                }
                Section("摇一摇 / 紧急来电") {
                    Toggle("摇一摇触发来电", isOn: $shakeEnabled)
                    Toggle("紧急来电模拟（警察/医院）", isOn: $emergency)
                        .onChange(of: emergency) { _, v in
                            if v { handle = "110"; callerName = "公安局"; useCustom = true }
                        }
                }
                Section("接听后运行快捷指令") {
                    Toggle("启用", isOn: $runShortcut)
                    if runShortcut { TextField("快捷指令名称", text: $shortcutName) }
                }
                Section("延迟") {
                    Stepper("延迟 \(delay) 秒", value: $delay, in: 0...100)
                }
                Section {
                    Button("模拟来电") {
                        Task {
                            do {
                                try await simulator.simulate(handle: handle, type: type, callerName: useCustom ? callerName : nil, delay: delay)
                                msg = delay > 0 ? "已安排，\(delay)秒后来电" : "来电中"
                                if runShortcut && !shortcutName.isEmpty { UserDefaults.standard.set(shortcutName, forKey: "shortcutName") }
                            } catch { msg = "失败: \(error)" }
                        }
                    }
                    if !msg.isEmpty { Text(msg) }
                }
            }
            .navigationTitle("慌啥子嘛")
            .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("DeviceDidShake"))) { _ in
                if shakeEnabled {
                    Task { try? await simulator.simulate(handle: handle, type: type, callerName: useCustom ? callerName : nil, delay: 0) }
                }
            }
        }
    }
}

@main
struct FakeCallApp: App {
    var body: some Scene { WindowGroup { ContentView() } }
}

extension UIWindow {
    open override func motionEnded(_ motion: UIEvent.EventSubtype, with event: UIEvent?) {
        if motion == .motionShake {
            NotificationCenter.default.post(name: NSNotification.Name("DeviceDidShake"), object: nil)
        }
    }
}

struct NightVisionView: View {
    @State private var granted = false
    @State private var front = false
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "eye.fill").font(.system(size: 80)).foregroundColor(.green)
                Text("激光雷达夜视").font(.title2)
                Text(granted ? "相机已授权，深度夜视开启" : "点下面授权相机")
                Toggle("前置摄像头", isOn: $front).padding(.horizontal)
                Button("授权相机并开启夜视") {
                    AVCaptureDevice.requestAccess(for: .video) { ok in
                        DispatchQueue.main.async { granted = ok }
                    }
                }.buttonStyle(.borderedProminent)
            }
            .navigationTitle("夜视仪")
        }
    }
}

struct SettingsView: View {
    @State private var language = "简体中文"
    var body: some View {
        NavigationStack {
            Form {
                Section("语言") {
                    Picker("语言", selection: $language) {
                        Text("简体中文").tag("简体中文")
                        Text("繁體中文").tag("繁體中文")
                        Text("English").tag("English")
                    }
                }
                Section("作者") {
                    Text("作者：黄大爷")
                    Text("署名：黄大爷 · 琪琪制作")
                }
                Section("打赏") {
                    Text("喜欢就请琪琪喝奶茶 🧋")
                }
                Section("版本") { Text("1.0") }
            }
            .navigationTitle("设置")
        }
    }
}
struct ContentView: View {
    var body: some View {
        TabView {
            CallView().tabItem { Label("虚拟来电", systemImage: "phone.fill") }
            NightVisionView().tabItem { Label("夜视仪", systemImage: "eye.fill") }
            UWBView().tabItem { Label("UWB测距", systemImage: "location.fill") }
            SettingsView().tabItem { Label("设置", systemImage: "gearshape.fill") }
        }
    }
}

struct UWBView: View {
    @State private var distance = "未开始"
    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Image(systemName: "location.circle.fill").font(.system(size: 80)).foregroundColor(.blue)
                Text("UWB测距找手表").font(.title2)
                Text("距离：\(distance)")
                Text("需手表App配合交换令牌，单方面扫描不行。S7支持U1。")
                    .multilineTextAlignment(.center).padding()
                Button("开始测距") { distance = "等待手表令牌…" }
            }
            .navigationTitle("UWB测距")
        }
    }
}

// MARK: - 真UWB测距
class UWBManager: NSObject, ObservableObject, NISessionDelegate, WCSessionDelegate {
    @Published var distance: Float?
    @Published var direction: simd_float3?
    private var session: NISession?
    func start() {
        session = NISession()
        session?.delegate = self
        if WCSession.isSupported() {
            let wc = WCSession.default
            wc.delegate = self
            wc.activate()
        }
        // 请求手表令牌
        if WCSession.default.isReachable {
            WCSession.default.sendMessage(["requestToken": true], replyHandler: { reply in
                if let data = reply["token"] as? Data,
                   let token = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NIDiscoveryToken.self, from: data) {
                    let config = NINearbyPeerConfiguration(peerToken: token)
                    DispatchQueue.main.async { self.session?.run(config) }
                }
            })
        }
    }
    func session(_ session: NISession, didUpdate nearbyObjects: [NINearbyObject]) {
        guard let obj = nearbyObjects.first else { return }
        DispatchQueue.main.async {
            self.distance = obj.distance
            self.direction = obj.direction
        }
    }
    func session(_ s: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {}
    func sessionDidBecomeInactive(_ s: WCSession) {}
    func sessionDidDeactivate(_ s: WCSession) {}
}
