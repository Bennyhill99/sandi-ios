import SwiftUI

/// The list of emergency contacts with buttons to add more. Used in setup and from the home screen.
struct ContactsEditor: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var showingAdd = false
    @State private var notice: String?
    @State private var removing: EmergencyContact?

    var body: some View {
        VStack(spacing: 14) {
            if let notice {
                Label(notice, systemImage: "checkmark.circle.fill")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.sandiMint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .transition(.opacity)
            }
            ForEach(settings.contacts) { contact in
                SandiCard(highlighted: true) {
                    HStack(spacing: 16) {
                        IconBadge(systemName: "person.fill", size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(contact.name).font(.sandiCardTitle).foregroundStyle(.white)
                            Text(contact.phone).font(.subheadline).foregroundStyle(Color.sandiSecondary)
                        }
                        Spacer()
                        Button { removing = contact } label: {
                            Image(systemName: "xmark")
                                .foregroundStyle(Color.sandiTertiary)
                                .frame(width: 44, height: 44)
                        }
                        .accessibilityLabel("Remove \(contact.name)")
                    }
                }
            }
            Button {
                PhoneContactPicker.present { add($0) }
            } label: {
                SandiCard(highlighted: settings.contacts.isEmpty) {
                    HStack(spacing: 16) {
                        IconBadge(systemName: "person.crop.circle.badge.plus", size: 44)
                        Text("Choose from my contacts").font(.sandiCardTitle).foregroundStyle(.white)
                    }
                }
            }
            Button { showingAdd = true } label: {
                SandiCard {
                    HStack(spacing: 16) {
                        IconBadge(systemName: "plus", active: false, size: 44)
                        Text("Enter a number").font(.sandiCardTitle).foregroundStyle(.white)
                    }
                }
            }
        }
        .buttonStyle(.plain)
        .sheet(isPresented: $showingAdd) {
            AddContactView { add($0) }
        }
        .confirmationDialog("Remove \(removing?.name ?? "this contact") from your emergency contacts?",
                            isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
                            titleVisibility: .visible) {
            Button("Remove", role: .destructive) {
                if let removing { settings.contacts.removeAll { $0.id == removing.id } }
                removing = nil
            }
        }
    }

    private func add(_ contact: EmergencyContact) {
        if settings.contacts.contains(where: { $0.phone == contact.phone }) {
            show("\(contact.name) is already an emergency contact")
        } else {
            settings.contacts.append(contact)
            show("\(contact.name) added to your SANDI emergency contacts")
        }
    }

    private func show(_ text: String) {
        withAnimation { notice = text }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            withAnimation { if notice == text { notice = nil } }
        }
    }
}

/// "Emergency contacts", opened from the home screen or settings.
struct ContactsView: View {
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        ZStack {
            SandiBackground()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    SandiHeading(title: "Emergency contacts",
                                 subtitle: "These people get a message, with your location if you've turned it on, when you press your charm.")
                        .padding(.bottom, 14)
                    ContactsEditor()
                }
                .padding(24)
            }
        }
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
                    Button("Add") {
                        onSave(EmergencyContact(name: name, phone: EmergencyContact.normalise(phone)))
                        dismiss()
                    }
                    .disabled(name.isEmpty || EmergencyContact.normalise(phone).count < 10)
                }
            }
        }
    }
}
