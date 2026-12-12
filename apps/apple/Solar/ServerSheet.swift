import SwiftUI

/// Edits the server host. Saving refreshes at once instead of waiting a minute.
struct ServerSheet: View {
    let model: SolarModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""

    var body: some View {
        Form {
            TextField("Server", text: $draft, prompt: Text("Your-Mac.local"))
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)
                #endif
            Text("The Mac's Local hostname, from System Settings > General > Sharing.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(minWidth: 360)
        .onAppear { draft = model.host }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    model.host = draft.trimmingCharacters(in: .whitespaces)
                    Task { await model.refresh() }
                    dismiss()
                }
            }
        }
    }
}
