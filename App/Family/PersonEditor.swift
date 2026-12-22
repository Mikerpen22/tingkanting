import ContactsUI
import SwiftUI

struct PersonEditor: View {
    @Environment(FamilyStore.self) private var family
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var phone = ""
    @State private var isBrowsingContacts = false

    private var canSave: Bool { !name.isEmpty && phone.count(where: \.isNumber) >= 8 }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button("從聯絡人選") { isBrowsingContacts = true }.foregroundStyle(Color(.action))
                    TextField("怎麼稱呼", text: $name, prompt: Text("怎麼稱呼，像是「女兒」").foregroundStyle(Color(.quiet)))
                    TextField("電話", text: $phone, prompt: Text("電話").foregroundStyle(Color(.quiet))).keyboardType(.phonePad).textContentType(.telephoneNumber)
                }
                .listRowBackground(Color(.soft))
            }
            .font(.title3)
            .scrollContentBackground(.hidden)
            .paper()
            .navigationTitle("先問誰")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存", systemImage: "checkmark") {
                        family.trusted = TrustedPerson(name: name, phone: phone)
                        dismiss()
                    }
                    .disabled(!canSave)
                }
            }
            .onAppear {
                name = family.trusted?.name ?? ""
                phone = family.trusted?.phone ?? ""
            }
            .sheet(isPresented: $isBrowsingContacts) {
                ContactPicker { pickedName, pickedPhone in
                    name = pickedName
                    phone = pickedPhone
                }
                .ignoresSafeArea()
            }
        }
    }
}

/// The system picker hands over one chosen number without the app asking to read all contacts.
private struct ContactPicker: UIViewControllerRepresentable {
    let onPick: (String, String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> CNContactPickerViewController {
        let picker = CNContactPickerViewController()
        picker.delegate = context.coordinator
        picker.displayedPropertyKeys = [CNContactPhoneNumbersKey]
        picker.predicateForEnablingContact = NSPredicate(format: "phoneNumbers.@count > 0")
        picker.predicateForSelectionOfContact = NSPredicate(format: "phoneNumbers.@count == 1")
        return picker
    }

    func updateUIViewController(_ picker: CNContactPickerViewController, context: Context) {}

    final class Coordinator: NSObject, CNContactPickerDelegate {
        private let onPick: (String, String) -> Void
        init(onPick: @escaping (String, String) -> Void) { self.onPick = onPick }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect contact: CNContact) {
            guard let number = contact.phoneNumbers.first?.value else { return }
            pick(contact, number)
        }

        func contactPicker(_ picker: CNContactPickerViewController, didSelect property: CNContactProperty) {
            guard let number = property.value as? CNPhoneNumber else { return }
            pick(property.contact, number)
        }

        private func pick(_ contact: CNContact, _ number: CNPhoneNumber) {
            onPick(CNContactFormatter.string(from: contact, style: .fullName) ?? "", number.stringValue)
        }
    }
}
