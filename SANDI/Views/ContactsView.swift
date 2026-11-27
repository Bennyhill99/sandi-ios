import SwiftUI

struct ContactsView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var showingAdd = false

    var body: some View {
        List {
            if settings.contacts.isEmpty {
                Text("Add the people SANDI should text in an emergency.")
                    .foregroundStyle(.secondary)
            }
            ForEach(settings.contacts) { contact in
                VStack(alignment: .leading) {
                    Text(contact.name).font(.headline)
                    Text(contact.phone).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .onDelete { settings.contacts.remove(atOffsets: $0) }
        }
        .scrollContentBackground(.hidden)
        .background(SandiBackground())
        .navigationTitle("Emergency contacts")
        .toolbar {
            Menu {
                Button {
                    PhoneContactPicker.present { add($0) }
                } label: {
                    Label("Choose from my contacts", systemImage: "person.crop.circle.badge.plus")
                }
                Button { showingAdd = true } label: { Label("Enter a number", systemImage: "keyboard") }
            } label: {
                Image(systemName: "plus")
            }
        }
        .sheet(isPresented: $showingAdd) {
            AddContactView { add($0) }
        }
    }
}

extension ContactsView {
    fileprivate func add(_ contact: EmergencyContact) {
        guard !settings.contacts.contains(where: { $0.phone == contact.phone }) else { return }
        settings.contacts.append(contact)
    }
}

struct AddContactView: View {
    let onSave: (EmergencyContact) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var phone = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Name", text: $name).textContentType(.name)
                TextField("Mobile number, e.g. +44 7700 900123", text: $phone)
                    .keyboardType(.phonePad)
                    .textContentType(.telephoneNumber)
            }
            .navigationTitle("New contact")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(EmergencyContact(name: name, phone: EmergencyContact.normalise(phone)))
                        dismiss()
                    }
                    .disabled(name.isEmpty || EmergencyContact.normalise(phone).count < 10)
                }
            }
        }
    }

}
