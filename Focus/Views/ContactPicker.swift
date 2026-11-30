import ContactsUI
import SwiftUI

/// Apple's contact picker. It needs no permission: only the picked number reaches Focus.
struct ContactPicker: UIViewControllerRepresentable {
    let onPick: (String) -> Void

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        // Always open the contact, so the user chooses which number.
        picker.predicateForSelectionOfContact = NSPredicate(value: false)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: CNContactPickerViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    final class Coordinator: NSObject, @preconcurrency CNContactPickerDelegate {
        private let onPick: (String) -> Void

        init(onPick: @escaping (String) -> Void) { self.onPick = onPick }

        @MainActor func contactPicker(_ picker: CNContactPickerViewController, didSelect property: CNContactProperty) {
            if let phone = property.value as? CNPhoneNumber { onPick(phone.stringValue) }
        }
    }
}
