import SwiftUI
import AppKit
import Combine

@main
struct Simgec: App {
    @NSApplicationDelegateAdaptor(Lifecycle.self) var delegate
    var body: some Scene {
        Window("Simgeç", id:"main") {
            PreferencesView(model: delegate.model)
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .commands { CommandGroup(replacing:.newItem) {} }
    }
}

@MainActor
final class Lifecycle: NSObject, NSApplicationDelegate {
    let model = Model()
    static var working = false
    private var pendingQuit = false
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { true }
    func applicationShouldTerminate(_ sender:NSApplication) -> NSApplication.TerminateReply {
        if !Self.working { return .terminateNow }
        pendingQuit = true
        return .terminateLater
    }
    func finish() {
        Self.working = false
        if pendingQuit { NSApp.reply(toApplicationShouldTerminate:true) }
    }
    static var finishAction: (() -> Void)?
    func applicationDidFinishLaunching(_ notification:Notification) {
        Self.finishAction = { [weak self] in self?.finish() }
        model.start(atLogin: Login.launchedBySystem)
    }
    func applicationDidBecomeActive(_ notification: Notification) {
        model.refreshLogin()
    }
}

@MainActor
final class FolderFilter: NSObject, NSOpenSavePanelDelegate {
    func panel(_ sender:Any, shouldEnable url: URL) -> Bool {
        url.standardizedFileURL.path == MenuPreference.folder.standardizedFileURL.path
    }
}

@MainActor
struct PreferencesView: View {
    @ObservedObject var model: Model
    private let accent = Color(red:0.32,green:0.37,blue:0.86)

    var body: some View {
        VStack(alignment:.leading,spacing:19) {
            HStack(spacing:12) {
                Image(nsImage:NSApp.applicationIconImage).resizable().frame(width:66,height:66)
                VStack(alignment:.leading,spacing:3) {
                    Text("Simgeç").font(.system(size:24,weight:.bold,design:.rounded))
                    Text("Menü çubuğu").foregroundStyle(.secondary)
                }
                Spacer()
                if model.busy { ProgressView().controlSize(.small) }
            }
            VStack(alignment:.leading,spacing:12) {
                Label("Sistem ve Uygulama Korumasını Geçersiz Kılma",systemImage:"menubar.rectangle")
                    .font(.headline)
                Text("Canlı Etkinlik kapatıldığında menü çubuğunda kalan küçük simgeyi gizler. Uygulamaların denetim izinleri aynı kalır.")
                    .fixedSize(horizontal:false,vertical:true)
                Divider()
                HStack(alignment:.firstTextBaseline,spacing:8) {
                    Image(systemName:"exclamationmark.triangle.fill").foregroundStyle(.orange)
                    Text("Simge gizliyken, yeni bir uygulama Mac’ini denetlediğinde de bu uyarıyı göremezsin.")
                        .fixedSize(horizontal:false,vertical:true)
                }
            }
            .padding(17)
            .background(.quaternary.opacity(0.55),in:RoundedRectangle(cornerRadius:16))
            VStack(alignment:.leading, spacing:6) {
                Toggle(isOn:Binding(get:{ model.loginRequested },set:{ requested in
                    if requested { model.loginConfirmation = true } else { model.turnOffLogin() }
                })) {
                    Label("Oturum açınca yeniden uygula", systemImage:"arrow.clockwise.circle")
                        .font(.headline)
                }
                .toggleStyle(.switch)
                .disabled(model.busy)
                .alert("Her oturumda yeniden uygulansın mı?",isPresented:$model.loginConfirmation) {
                    Button("Vazgeç",role:.cancel) {}
                    Button("Şimdi ve her girişte uygula") { model.run(restore:false, enabling:true) }
                } message: {
                    Text("Simgeç giriş öğelerine eklenir. Her girişte yalnızca sistem denetimi simgesini bir kez gizlemeyi dener. Yeni uygulamalar için de bu uyarı görünmez. Diğer simgeler aynı kalır.")
                }
                if model.loginRequested && !model.serviceEnabled {
                    Button("Giriş Öğeleri ayarlarını aç") { Login.showSettings() }
                    Text("Otomatik uygulama etkin değil. Sistem Ayarları’nda Simgeç’e izin ver.")
                        .foregroundStyle(.orange).font(.callout)
                } else {
                    Text("Simgeç oturum açıldığında menü çubuğu hazır olur olmaz tercihini uygular ve kapanır.")
                        .foregroundStyle(.secondary).font(.callout)
                        .fixedSize(horizontal:false,vertical:true)
                }
            }
            Divider()
            Text(model.message.isEmpty ? (model.restoreAvailable ? "Önceki tercihin kayıtlı. Geri al, girişte uygulamayı da kapatır." : "İlk işlemde Denetim Merkezi’nin Preferences klasörü için izin istenir.") : model.message)
                .font(.callout).foregroundStyle(model.failure ? Color.red : Color.secondary)
                .fixedSize(horizontal:false,vertical:true)
                .frame(minHeight:40,alignment:.topLeading)
            HStack {
                Button("Geri al",systemImage:"arrow.uturn.backward") { model.run(restore:true) }
                    .disabled(!model.restoreAvailable)
                Spacer()
                if model.waitingForMenu {
                    Button("Bu kez atla") { model.cancelLogin() }
                }
                Button(model.restoreAvailable ? "Yeniden uygula" : "Simgeyi gizle",systemImage:"eye.slash") {
                    if model.waitingForMenu { model.cancelLogin() }
                    model.consent = true
                }
                    .buttonStyle(.borderedProminent).tint(accent)
            }
            .controlSize(.regular)
            .disabled(model.busy)
        }
        .padding(.horizontal,25).padding(.top,26).padding(.bottom,23)
        .frame(width:475)
        .alert("Denetim simgesi gizlensin mi?",isPresented:$model.consent) {
            Button("Vazgeç",role:.cancel) {}
            Button("Simgeyi gizle") { model.run(restore:false) }
        } message: {
            Text("Yalnızca sistem denetimi simgesi gizlenir. Diğer uygulamaların simgeleri yerinde kalır. Yeni uygulamaların denetim uyarısı da görünmez.")
        }
    }

}

@MainActor
final class Model: ObservableObject {
    @Published var restoreAvailable = MenuPreference.canRestore
    @Published var busy = false
    @Published var failure = false
    @Published var message = ""
    @Published var consent = false
    @Published var loginRequested = Login.optedIn
    @Published var serviceEnabled = Login.enabled
    @Published var loginConfirmation = false
    @Published var waitingForMenu = false
    private var access: URL?
    private var loginTask: Task<Void,Never>?

    func refreshLogin() {
        loginRequested = Login.optedIn
        serviceEnabled = Login.enabled
    }

    func start(atLogin: Bool) {
        guard Login.policy(atLogin:atLogin).shouldApply, loginTask == nil else { return }
        // Common case: start immediately without scheduling a timer.
        if Login.menuReady {
            run(restore:false, automatic:true)
            return
        }
        waitingForMenu = true
        message = "Menü çubuğu hazırlanıyor…"
        loginTask = Task {
            let start = ContinuousClock.now
            do {
                try await LoginTiming.waitForMenu(
                    ready: { Login.menuReady },
                    elapsed: { start.duration(to: .now) },
                    pause: { try await Task.sleep(for: $0) }
                )
            } catch { return }
            waitingForMenu = false
            loginTask = nil
            guard Login.policy(atLogin:atLogin).shouldApply else {
                message = "Girişte uygulama atlandı."
                return
            }
            run(restore:false, automatic:true)
        }
    }

    func cancelLogin() {
        loginTask?.cancel()
        loginTask = nil
        waitingForMenu = false
        message = "Bu oturumda otomatik işlem atlandı."
    }

    func turnOffLogin() {
        cancelLogin()
        failure = false
        do {
            try Login.disable()
            message = "Otomatik uygulama kapatıldı. Mevcut menü tercihin değişmedi."
        } catch {
            failure = true
            message = "Otomatik uygulama kapalı. Giriş öğesini Sistem Ayarları’ndan kaldırman gerekebilir."
        }
        refreshLogin()
    }

    private func chooseFolder() throws -> URL? {
        let target = MenuPreference.folder.standardizedFileURL
        let panel = NSOpenPanel()
        let filter = FolderFilter()
        panel.delegate = filter
        panel.directoryURL = target
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = false
        panel.allowsMultipleSelection = false
        panel.showsHiddenFiles = true
        panel.prompt = "İzin ver"
        panel.message = "Denetim Merkezi’nin menü ayarlarına erişmek için bu Preferences klasörünü seç."
        guard withExtendedLifetime(filter, { panel.runModal() }) == .OK, let url = panel.url else { return nil }
        guard url.standardizedFileURL.path == target.path else { throw MenuFailure.location }
        return url
    }

    func run(restore: Bool, enabling: Bool = false, automatic: Bool = false) {
        guard !busy else { return }
        if !automatic && waitingForMenu { cancelLogin() }
        failure = false
        do {
            if access == nil {
                let folder: URL
                if automatic {
                    folder = try Login.recalledFolder()
                } else if let picked = try chooseFolder() {
                    folder = picked
                } else {
                    message = "İşlem iptal edildi. Menü ayarı değiştirilmedi."
                    return
                }
                _ = folder.startAccessingSecurityScopedResource()
                access = folder
            }
        } catch {
            message = automatic ? "Klasöre erişilemedi. Yeniden uygula ile klasörü tekrar seç." : error.localizedDescription
            failure = true
            return
        }
        guard let folder = access else { return }
        busy = true
        Lifecycle.working = true
        message = "Menü tercihi kaydediliyor…"
        Task {
            var closeAfterSuccess = false
            defer {
                restoreAvailable = MenuPreference.canRestore
                refreshLogin()
                busy = false
                Lifecycle.finishAction?()
                if closeAfterSuccess { NSApp.terminate(nil) }
            }
            do {
                try await Task.detached(priority:.userInitiated) {
                    if restore { try MenuPreference.restore() } else { try MenuPreference.apply(automatic:automatic) }
                }.value
            } catch {
                failure = true
                message = error.localizedDescription
                access?.stopAccessingSecurityScopedResource()
                access = nil
                return
            }
            do {
                if restore {
                    try Login.disable()
                    message = "Önceki tercih geri yüklendi. Simgenin yenilenmesi için oturumu yeniden açman gerekebilir."
                } else if enabling {
                    try Login.enable(folder:folder)
                    message = Login.enabled ? "Tercih kaydedildi. Her oturum açılışında bir kez uygulanacak." : "Tercih kaydedildi. Otomatik uygulama için macOS onayı bekleniyor."
                } else {
                    if Login.optedIn && !automatic { try Login.remember(folder) }
                    message = "Tercih kaydedildi. Ekrandaki sonuç kontrol edilmedi. Simge görünüyorsa Yeniden uygula’yı kullan."
                    closeAfterSuccess = automatic
                }
            } catch {
                failure = true
                message = restore
                    ? "Menü tercihi geri yüklendi. Giriş öğesini Sistem Ayarları’ndan kaldırman gerekebilir."
                    : "Menü tercihi kaydedildi. Giriş ayarı kaydedilemedi. " + error.localizedDescription
            }
        }
    }
}
