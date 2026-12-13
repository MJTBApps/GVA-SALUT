import Foundation
import Capacitor
import UIKit
import WebKit
import WidgetKit
import UserNotifications
import StoreKit

/// Mismo puente que NavegadorPlugin.java: navegador real del sistema (WKWebView), oculto
/// detrás de la app, para la consulta pública de la GVA. No se toca el User-Agent.
/// Si Cloudflare necesita a la persona, la app llama a mostrar() y el usuario lo resuelve.
@objc(NavegadorPlugin)
public class NavegadorPlugin: CAPPlugin, CAPBridgedPlugin, WKNavigationDelegate {
    public let identifier = "NavegadorPlugin"
    public let jsName = "Navegador"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "abrir", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "ejecutar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "mostrar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "ocultar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "cerrar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "widget", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "compartir", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "avisos", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "premiumEstado", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "premiumComprar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "premiumRestaurar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "version", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "actualizacion", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "tienda", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "valorar", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "vibrar", returnType: CAPPluginReturnPromise)
    ]

    private var capa: UIView?
    private var web: WKWebView?
    private var titulo: UILabel?
    private var pendienteAbrir: CAPPluginCall?

    private func crear() {
        if web != nil { return }
        guard let host = bridge?.viewController?.view else { return }

        let c = UIView(frame: host.bounds)
        c.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        c.backgroundColor = .white

        let barra = UIView()
        barra.translatesAutoresizingMaskIntoConstraints = false
        barra.backgroundColor = UIColor(red: 0x0f/255, green: 0x17/255, blue: 0x2a/255, alpha: 1)
        let t = UILabel()
        t.translatesAutoresizingMaskIntoConstraints = false
        t.textColor = .white
        t.font = .boldSystemFont(ofSize: 16)
        t.text = "Verificación de seguridad"
        let listo = UIButton(type: .system)
        listo.translatesAutoresizingMaskIntoConstraints = false
        listo.setTitle("Listo", for: .normal)
        listo.setTitleColor(.white, for: .normal)
        listo.addTarget(self, action: #selector(pulsarListo), for: .touchUpInside)
        barra.addSubview(t); barra.addSubview(listo)

        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()
        let w = WKWebView(frame: .zero, configuration: cfg)
        w.translatesAutoresizingMaskIntoConstraints = false
        w.navigationDelegate = self

        c.addSubview(barra); c.addSubview(w)
        NSLayoutConstraint.activate([
            barra.topAnchor.constraint(equalTo: c.topAnchor),
            barra.leadingAnchor.constraint(equalTo: c.leadingAnchor),
            barra.trailingAnchor.constraint(equalTo: c.trailingAnchor),
            t.leadingAnchor.constraint(equalTo: barra.leadingAnchor, constant: 16),
            t.bottomAnchor.constraint(equalTo: barra.bottomAnchor, constant: -12),
            t.topAnchor.constraint(equalTo: c.safeAreaLayoutGuide.topAnchor, constant: 12),
            listo.trailingAnchor.constraint(equalTo: barra.trailingAnchor, constant: -16),
            listo.centerYAnchor.constraint(equalTo: t.centerYAnchor),
            w.topAnchor.constraint(equalTo: barra.bottomAnchor),
            w.leadingAnchor.constraint(equalTo: c.leadingAnchor),
            w.trailingAnchor.constraint(equalTo: c.trailingAnchor),
            w.bottomAnchor.constraint(equalTo: c.bottomAnchor)
        ])

        // Detrás de la app: funciona como cualquier página, pero no se ve
        host.insertSubview(c, at: 0)
        capa = c; web = w; titulo = t
    }

    @objc private func pulsarListo() {
        ocultarVista()
        notifyListeners("cerrado", data: [:])
    }

    private func ocultarVista() {
        guard let c = capa, let host = c.superview else { return }
        host.sendSubviewToBack(c)
    }

    public func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        pendienteAbrir?.resolve(["url": webView.url?.absoluteString ?? ""])
        pendienteAbrir = nil
    }

    public func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        pendienteAbrir?.reject(error.localizedDescription); pendienteAbrir = nil
    }

    public func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        pendienteAbrir?.reject(error.localizedDescription); pendienteAbrir = nil
    }

    @objc func abrir(_ call: CAPPluginCall) {
        guard let s = call.getString("url"), s.hasPrefix("https://svsiscv.san.gva.es/"), let url = URL(string: s) else {
            call.reject("Solo se abre la consulta pública de la GVA"); return
        }
        DispatchQueue.main.async {
            self.crear()
            self.pendienteAbrir?.reject("Sustituida por otra carga")
            self.pendienteAbrir = call
            self.web?.load(URLRequest(url: url))
        }
    }

    @objc func ejecutar(_ call: CAPPluginCall) {
        let js = call.getString("js") ?? "null"
        DispatchQueue.main.async {
            guard let w = self.web else { call.reject("El navegador no está abierto"); return }
            // Igual que Android: se devuelve el resultado como texto JSON
            w.evaluateJavaScript("JSON.stringify((function(){ return (\(js)); })())") { valor, error in
                if let e = error { call.reject(e.localizedDescription); return }
                call.resolve(["valor": (valor as? String) ?? "null"])
            }
        }
    }

    @objc func mostrar(_ call: CAPPluginCall) {
        let t = call.getString("titulo") ?? "Verificación de seguridad"
        DispatchQueue.main.async {
            self.crear()
            self.titulo?.text = t
            if let c = self.capa { c.superview?.bringSubviewToFront(c) }
            call.resolve()
        }
    }

    @objc func ocultar(_ call: CAPPluginCall) {
        DispatchQueue.main.async { self.ocultarVista(); call.resolve() }
    }

    @objc func cerrar(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            self.capa?.removeFromSuperview()
            self.capa = nil; self.web = nil; self.titulo = nil
            self.pendienteAbrir?.reject("Cerrado"); self.pendienteAbrir = nil
            call.resolve()
        }
    }

    /// Guarda el resumen para el widget (grupo de apps compartido) y lo repinta.
    @objc func widget(_ call: CAPPluginCall) {
        let d = UserDefaults(suiteName: "group.es.mjtbapps.mibolsa")
        d?.set(call.getString("titulo") ?? "Mi Bolsa", forKey: "titulo")
        d?.set(call.getString("linea1") ?? "", forKey: "linea1")
        d?.set(call.getString("linea2") ?? "", forKey: "linea2")
        if #available(iOS 14.0, *) { WidgetCenter.shared.reloadAllTimelines() }
        call.resolve()
    }

    /// Comparte la imagen de «Mi situación» con el menú de compartir de iOS.
    @objc func compartir(_ call: CAPPluginCall) {
        var b64 = call.getString("imagen") ?? ""
        if let coma = b64.firstIndex(of: ",") { b64 = String(b64[b64.index(after: coma)...]) }
        guard let datos = Data(base64Encoded: b64), let img = UIImage(data: datos) else {
            call.reject("Imagen no válida"); return
        }
        let texto = call.getString("texto") ?? ""
        DispatchQueue.main.async {
            guard let vc = self.bridge?.viewController else { call.reject("Sin pantalla"); return }
            let av = UIActivityViewController(activityItems: [img, texto], applicationActivities: nil)
            if let pop = av.popoverPresentationController {
                pop.sourceView = vc.view
                pop.sourceRect = CGRect(x: vc.view.bounds.midX, y: vc.view.bounds.maxY - 40, width: 1, height: 1)
            }
            vc.present(av, animated: true) { call.resolve() }
        }
    }

    /// Avisos programados en el propio móvil (sin servidor): borra los anteriores y programa
    /// la lista que manda la app [{id, fecha (ms), titulo, texto}]. Pide permiso la primera vez.
    @objc func avisos(_ call: CAPPluginCall) {
        let lista = call.getArray("avisos", JSObject.self) ?? []
        let c = UNUserNotificationCenter.current()
        c.requestAuthorization(options: [.alert, .sound, .badge]) { ok, _ in
            c.getPendingNotificationRequests { pend in
                c.removePendingNotificationRequests(withIdentifiers: pend.map { $0.identifier }.filter { $0.hasPrefix("mb-") })
                guard ok else { call.resolve(["permiso": false]); return }
                var n = 0
                for a in lista {
                    guard let id = a["id"] as? String, let ms = a["fecha"] as? Double else { continue }
                    let fecha = Date(timeIntervalSince1970: ms / 1000)
                    if fecha <= Date() { continue }
                    let ct = UNMutableNotificationContent()
                    ct.title = (a["titulo"] as? String) ?? "Mi Bolsa Salut"
                    ct.body = (a["texto"] as? String) ?? ""
                    ct.sound = .default
                    let comp = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: fecha)
                    c.add(UNNotificationRequest(identifier: "mb-" + id, content: ct,
                        trigger: UNCalendarNotificationTrigger(dateMatching: comp, repeats: false)))
                    n += 1
                }
                call.resolve(["permiso": true, "programados": n])
            }
        }
    }

    // MARK: Premium (pago único que quita los anuncios) con StoreKit 2
    static let premiumId = "mibolsa_premium"

    private func tienePremium() async -> Bool {
        for await r in Transaction.currentEntitlements {
            if case .verified(let t) = r, t.productID == Self.premiumId, t.revocationDate == nil { return true }
        }
        return false
    }

    private func estado(_ call: CAPPluginCall) async {
        let premium = await tienePremium()
        var precio = ""
        if let p = try? await Product.products(for: [Self.premiumId]).first { precio = p.displayPrice }
        call.resolve(["premium": premium, "fiable": true, "precio": precio])
    }

    @objc func premiumEstado(_ call: CAPPluginCall) {
        Task { await estado(call) }
    }

    @objc func premiumRestaurar(_ call: CAPPluginCall) {
        Task {
            try? await AppStore.sync()
            await estado(call)
        }
    }

    @objc func premiumComprar(_ call: CAPPluginCall) {
        Task {
            do {
                var lista = try await Product.products(for: [Self.premiumId])
                if lista.isEmpty { try? await Task.sleep(nanoseconds: 1_500_000_000); lista = try await Product.products(for: [Self.premiumId]) }
                guard let p = lista.first else { call.reject("La App Store no ha respondido. Inténtalo de nuevo en unos segundos."); return }
                // En iPad (y con varias ventanas) la hoja de compra necesita saber en qué ventana salir
                let r: Product.PurchaseResult
                if #available(iOS 17.0, *), let escena = await MainActor.run(body: { self.bridge?.viewController?.view.window?.windowScene }) {
                    r = try await p.purchase(confirmIn: escena)
                } else {
                    r = try await p.purchase()
                }
                switch r {
                case .success(let v):
                    if case .verified(let t) = v { await t.finish(); call.resolve(["premium": true]) }
                    else { call.reject("No se pudo verificar la compra") }
                case .userCancelled:
                    call.resolve(["premium": false, "cancelado": true])
                case .pending:
                    call.resolve(["premium": false, "pendiente": true])
                @unknown default:
                    call.resolve(["premium": false])
                }
            } catch {
                call.reject("Compra no completada: \(error.localizedDescription)")
            }
        }
    }

    // ── Versión, actualizaciones y valoración ──
    static let appStoreId = "6836445682"

    private func versionInstalada() -> String {
        return Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    }

    @objc func version(_ call: CAPPluginCall) {
        // pruebas = TestFlight (recibo «sandboxReceipt») o compilación de Xcode: anuncios de prueba
        let recibo = Bundle.main.appStoreReceiptURL?.lastPathComponent ?? ""
        var pruebas = recibo == "sandboxReceipt"
        #if DEBUG
        pruebas = true
        #endif
        call.resolve(["version": versionInstalada(), "build": Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "", "pruebas": pruebas])
    }

    /// Compara la versión instalada con la de la App Store (consulta pública de iTunes).
    @objc func actualizacion(_ call: CAPPluginCall) {
        let id = Bundle.main.bundleIdentifier ?? "es.mjtbapps.mibolsa"
        guard let url = URL(string: "https://itunes.apple.com/lookup?bundleId=\(id)&country=es&t=\(Int(Date().timeIntervalSince1970))") else { call.resolve(["hay": false]); return }
        var req = URLRequest(url: url); req.cachePolicy = .reloadIgnoringLocalCacheData; req.timeoutInterval = 10
        URLSession.shared.dataTask(with: req) { data, _, _ in
            let inst = self.versionInstalada()
            guard let data = data,
                  let j = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let r = (j["results"] as? [[String: Any]])?.first,
                  let v = r["version"] as? String else { call.resolve(["hay": false, "instalada": inst]); return }
            let hay = inst.compare(v, options: .numeric) == .orderedAscending
            call.resolve(["hay": hay, "version": v, "instalada": inst])
        }.resume()
    }

    @objc func tienda(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            if let u = URL(string: "itms-apps://apps.apple.com/app/id\(Self.appStoreId)") { UIApplication.shared.open(u) }
            call.resolve()
        }
    }

    /// Vibración de «éxito» del sistema para las celebraciones.
    @objc func vibrar(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            let g = UINotificationFeedbackGenerator()
            g.prepare()
            g.notificationOccurred(.success)
            call.resolve()
        }
    }

    /// Hoja nativa de valoración (Apple decide si se enseña: como mucho 3 veces al año).
    @objc func valorar(_ call: CAPPluginCall) {
        DispatchQueue.main.async {
            if let escena = UIApplication.shared.connectedScenes.first(where: { $0.activationState == .foregroundActive }) as? UIWindowScene {
                SKStoreReviewController.requestReview(in: escena)
            }
            call.resolve()
        }
    }
}
