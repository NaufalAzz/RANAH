import Flutter
import UIKit
import ContactsUI
import Contacts

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, CNContactPickerDelegate {
  private var contactChannel: FlutterMethodChannel?
  private var pendingContactResult: FlutterResult?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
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
