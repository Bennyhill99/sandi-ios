import ContactsUI
import UIKit

/// Opens the iOS contact picker so the user can choose a contact's mobile number.
/// The system picker runs out of process, so SANDI needs no Contacts permission
/// and only sees the one contact the user picks.
@MainActor
enum PhoneContactPicker {
    private static var delegate: Delegate?

    static func present(onPick: @escaping (EmergencyContact) -> Void) {
        guard let presenter = topViewController() else { return }
        let picker = CNContactPickerViewController()
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
        // Tapping a contact adds them straight away, using their mobile number.
        // (Before, contacts with several numbers opened their card and needed the number
        // itself tapped, which testers didn't find.)
        picker.predicateForSelectionOfContact = NSPredicate(value: true)
        let d = Delegate(onPick: onPick)
        delegate = d
        picker.delegate = d
        presenter.present(picker, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }

    private final class Delegate: NSObject, CNContactPickerDelegate {
        let onPick: (EmergencyContact) -> Void
        init(onPick: @escaping (EmergencyContact) -> Void) { self.onPick = onPick }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            guard let number = Self.bestNumber(for: contact) else { return }
            deliver(contact, number)
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
            guard let number = (contactProperty.value as? CNPhoneNumber)?.stringValue else { return }
            deliver(contactProperty.contact, number)
        }

        /// Prefer a mobile number, since alerts are sent as texts.
        static func bestNumber(for contact: CNContact) -> String? {
            let numbers = contact.phoneNumbers
            let mobileLabels = [CNLabelPhoneNumberMobile, CNLabelPhoneNumberiPhone]
            let mobile = numbers.first { mobileLabels.contains($0.label ?? "") }
                ?? numbers.first { EmergencyContact.normalise($0.value.stringValue).hasPrefix("+447") }
            return (mobile ?? numbers.first)?.value.stringValue
        }

        private func deliver(_ contact: CNContact, _ number: String) {
            let name = CNContactFormatter.string(from: contact, style: .fullName) ?? "Contact"
            onPick(EmergencyContact(name: name, phone: EmergencyContact.normalise(number)))
        }
    }
}
