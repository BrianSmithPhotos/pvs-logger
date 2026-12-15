import SwiftUI

/// Edits the server base URL. Saving refreshes at once instead of waiting a minute.
struct ServerSheet: View {
    let model: SolarModel
    @Environment(\.dismiss) private var dismiss
    @State private var draft = ""

    var body: some View {
        Form {
            TextField("Server", text: $draft, prompt: Text("https://solar.tailnet.ts.net"))
                .autocorrectionDisabled()
                #if os(iOS)
                .textInputAutocapitalization(.never)   // the server path is case-sensitive
                .keyboardType(.URL)
                #endif
            Text("Base URL only; the app adds /api. Tailscale: https://<mac>.<tailnet>.ts.net. Home LAN: http://<mac>.local:8080.")
                .font(.inter(.caption))
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(minWidth: 360)
        .onAppear { draft = model.server }
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    model.server = draft.trimmingCharacters(in: .whitespaces)
                    Task { await model.refresh() }
                    dismiss()
                }
            }
        }
    }
}
