import Flutter
import UIKit
import ContactsUI
import Contacts
import Security
import LocalAuthentication

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, CNContactPickerDelegate {
  private var contactChannel: FlutterMethodChannel?
  private var pendingContactResult: FlutterResult?
  private var vault: ContactVault?
  private var vaultChannel: FlutterMethodChannel?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    vault = ContactVault()
    vaultChannel = FlutterMethodChannel(name: "ranah/contact_vault", binaryMessenger: engineBridge.applicationRegistrar.messenger())
    vaultChannel?.setMethodCallHandler { [weak self] call, result in
      guard let vault = self?.vault else { result(FlutterError(code: "VAULT_UNAVAILABLE", message: "Penyimpanan kontak belum tersedia.", details: nil)); return }
      vault.handle(call, result: result)
    }
    contactChannel = FlutterMethodChannel(
      name: "ranah/phone_dialer",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    contactChannel?.setMethodCallHandler { [weak self] call, result in
      guard call.method == "pickContact" else {
        result(FlutterMethodNotImplemented)
        return
      }
      guard let self = self else {
        result(FlutterError(code: "PICKER_UNAVAILABLE", message: "Pemilih kontak tidak tersedia.", details: nil))
        return
      }
      self.pickContact(result: result)
    }
  }

  private func pickContact(result: @escaping FlutterResult) {
    guard pendingContactResult == nil else {
      result(FlutterError(code: "PICKER_BUSY", message: "Pemilih kontak masih terbuka.", details: nil))
      return
    }
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    guard var presenter = scenes.flatMap({ $0.windows }).first(where: { $0.isKeyWindow })?.rootViewController else {
      result(FlutterError(code: "PICKER_UNAVAILABLE", message: "Layar kontak belum tersedia.", details: nil))
      return
    }
    while let presented = presenter.presentedViewController { presenter = presented }
    let picker = CNContactPickerViewController()
    picker.delegate = self
    picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
    picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
    picker.predicateForSelectionOfContact = NSPredicate(value: false)
    picker.predicateForSelectionOfProperty = NSPredicate(format: "key == 'phoneNumbers'")
    pendingContactResult = result
    presenter.present(picker, animated: true)
  }

  func contactPickerDidCancel(_ picker: CNContactPickerViewController) {
    let result = pendingContactResult
    pendingContactResult = nil
    result?(nil)
  }

  func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
    let result = pendingContactResult
    pendingContactResult = nil
    guard let number = contactProperty.value as? CNPhoneNumber else {
      result?(nil)
      return
    }
    let name = CNContactFormatter.string(from: contactProperty.contact, style: .fullName) ?? ""
    result?(["name": name, "number": number.stringValue])
  }
}

private final class ContactVault {
  private let service = (Bundle.main.bundleIdentifier ?? "ranah") + ".contacts.v1"
  private var until = Date.distantPast
  private var context: LAContext?
  private var observer: NSObjectProtocol?
  private var generation = 0
  init() {
    observer = NotificationCenter.default.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in self?.lock() }
  }
  deinit { if let observer = observer { NotificationCenter.default.removeObserver(observer) } }
  private func lock() { until = .distantPast; generation += 1; context?.invalidate() }
  private func query(_ key: String) -> [String: Any] {
    [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: key]
  }
  private func read(_ key: String) throws -> String? {
    var request = query(key)
    request[kSecReturnData as String] = true
    request[kSecMatchLimit as String] = kSecMatchLimitOne
    var value: CFTypeRef?
    let status = SecItemCopyMatching(request as CFDictionary, &value)
    if status == errSecItemNotFound { return nil }
    guard status == errSecSuccess, let data = value as? Data, let text = String(data: data, encoding: .utf8) else { throw NSError(domain: "RANAHVault", code: Int(status)) }
    return text
  }
  private func write(_ key: String, value: String) throws {
    let data = Data(value.utf8)
    var request = query(key)
    request[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    request[kSecValueData as String] = data
    let added = SecItemAdd(request as CFDictionary, nil)
    let status = added == errSecDuplicateItem ? SecItemUpdate(query(key) as CFDictionary, [kSecValueData as String: data] as CFDictionary) : added
    guard status == errSecSuccess else { throw NSError(domain: "RANAHVault", code: Int(status)) }
  }
  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    do {
      let enabled = try read("policy") == "1"
      let locked = enabled && Date() >= until
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "status":
        var error: NSError?
        result(["enabled": enabled, "locked": locked, "supported": LAContext().canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)])
      case "lock": lock(); result(nil)
      case "authenticate":
        guard context == nil else { result(false); return }
        let auth = LAContext()
        var error: NSError?
        guard auth.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else { result(false); return }
        context = auth
        let version = generation
        auth.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "Buka kontak tambahan RANAH pada perangkat ini.") { [weak self] success, _ in
          DispatchQueue.main.async {
            guard let self = self else { result(false); return }
            self.context = nil
            let approved = success && version == self.generation
            self.until = approved ? Date().addingTimeInterval(120) : .distantPast
            result(approved)
          }
        }
      case "setProtection":
        guard Date() < until else { result(FlutterError(code: "LOCKED", message: "Buka perlindungan terlebih dahulu.", details: nil)); return }
        try write("policy", value: args["enabled"] as? Bool == true ? "1" : "0")
        result(nil)
      case "read", "write":
        guard !locked else { result(FlutterError(code: "LOCKED", message: "Kontak tambahan terkunci.", details: nil)); return }
        guard let key = args["key"] as? String, key.hasPrefix("ranah.contacts.v1.") else { throw NSError(domain: "RANAHVault", code: 1) }
        if call.method == "read" { result(try read(key)) }
        else { guard let value = args["value"] as? String else { throw NSError(domain: "RANAHVault", code: 1) }; try write(key, value: value); result(nil) }
      default: result(FlutterMethodNotImplemented)
      }
    } catch {
      result(FlutterError(code: "VAULT_UNAVAILABLE", message: "Penyimpanan kontak terlindung belum dapat dibuka. Data lama dipertahankan.", details: nil))
    }
  }
}
