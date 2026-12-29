import SwiftUI
import AppKit
import Combine

@main
struct Simgec: App {
    @NSApplicationDelegateAdaptor(Lifecycle.self) var delegate
    var body: some Scene {
        Window("Simgeç", id:"main") {
            PreferencesView()
        }
        .windowResizability(.contentSize)
        .windowStyle(.hiddenTitleBar)
        .commands { CommandGroup(replacing:.newItem) {} }
    }
}

@MainActor
final class Lifecycle: NSObject, NSApplicationDelegate {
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
    @StateObject private var model = Model()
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
            Text(model.message.isEmpty ? (model.restoreAvailable ? "Önceki tercihin kayıtlı. Simge geri gelirse yeniden uygulayabilir veya eski ayara dönebilirsin." : "İlk işlemde Denetim Merkezi’nin Preferences klasörü için izin istenir. Uygulama kapandığında arka planda çalışmaz.") : model.message)
                .font(.callout).foregroundStyle(model.failure ? Color.red : Color.secondary)
                .fixedSize(horizontal:false,vertical:true)
                .frame(minHeight:40,alignment:.topLeading)
            HStack {
                Button("Geri al",systemImage:"arrow.uturn.backward") { model.run(restore:true) }
                    .disabled(!model.restoreAvailable)
                Spacer()
                Button(model.restoreAvailable ? "Yeniden uygula" : "Simgeyi gizle",systemImage:"eye.slash") { model.consent = true }
                    .buttonStyle(.borderedProminent).tint(accent)
            }
            .controlSize(.large)
            .disabled(model.busy)
        }
        .padding(.horizontal,25).padding(.top,26).padding(.bottom,23)
        .frame(width:475)
        .alert("Denetim simgesi gizlensin mi?",isPresented:$model.consent) {
            Button("Vazgeç",role:.cancel) {}
            Button("Simgeyi gizle") { model.run(restore:false) }
        } message: {
            Text("Bu değişiklik tüm uygulamalar için geçerlidir. Simgeç’i açıp Geri al ile önceki menü tercihini geri yükleyebilirsin.")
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
    private var access: URL?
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

    func run(restore:Bool) {
        guard !busy else { return }
        failure = false
        do {
            if access == nil {
                guard let folder = try chooseFolder() else {
                    message = "İşlem iptal edildi. Menü ayarı değiştirilmedi."
                    return
                }
                _ = folder.startAccessingSecurityScopedResource()
                access = folder
            }
        } catch {
            message = error.localizedDescription
            failure = true
            return
        }
        busy = true
        Lifecycle.working = true
        message = "Menü tercihi kaydediliyor…"
        Task {
            defer {
                restoreAvailable = MenuPreference.canRestore
                busy = false
                Lifecycle.finishAction?()
            }
            do {
                try await Task.detached(priority:.userInitiated) {
                    if restore { try MenuPreference.restore() } else { try MenuPreference.apply() }
                }.value
                message = restore
                    ? "Önceki tercih geri yüklendi. Simgenin yenilenmesi için oturumu yeniden açman gerekebilir."
                    : "Tercih kaydedildi. Ekrandaki sonuç kontrol edilmedi. Simge görünüyorsa Yeniden uygula’yı kullan."
            } catch {
                failure = true
                message = error.localizedDescription
                access?.stopAccessingSecurityScopedResource()
                access = nil
            }
        }
    }
}
