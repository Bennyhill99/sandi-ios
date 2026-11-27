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
        // One number: picking the contact is enough. Several: the user picks which number.
        picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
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
            guard let number = contact.phoneNumbers.first?.value.stringValue else { return }
            deliver(contact, number)
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contactProperty: CNContactProperty) {
            guard let number = (contactProperty.value as? CNPhoneNumber)?.stringValue else { return }
            deliver(contactProperty.contact, number)
        }

        private func deliver(_ contact: CNContact, _ number: String) {
            let name = CNContactFormatter.string(from: contact, style: .fullName) ?? "Contact"
            onPick(EmergencyContact(name: name, phone: EmergencyContact.normalise(number)))
        }
    }
}
