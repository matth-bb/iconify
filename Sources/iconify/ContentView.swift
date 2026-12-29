import IconKit
import SwiftUI

struct ContentView: View {
    @State private var doc = IconDocument()
    @State private var choosingFolder = false
    @State private var folderToReplace: URL?
    @State private var errorMessage: String?
    @State private var nameError = NameErrorVisibility()
    @FocusState private var nameFocused: Bool

    var body: some View {
        // One render serves the preview and gates Save: every output runs the same artwork drawing,
        // which fails only because of the document, so if the Mac icon renders, all of them do.
        // Known limit: renders the full 1024 px icon on the main thread on every change; move it off the main
        // thread or debounce it if typing or dragging a slider lags.
        let preview = Result { try IconRenderer.macImage(doc) }
        // The sidebar always shows, because Save lives in it: no toggle, and a fixed column visibility so
        // dragging the divider can't collapse it either.
        NavigationSplitView(columnVisibility: .constant(.all)) {
            SidebarForm(doc: $doc, errorMessage: $errorMessage, nameError: $nameError, nameFocused: $nameFocused)
                // Pinned below the form, so Save stays in view while the controls scroll; a safe-area bar
                // also gives the form a scroll edge effect under it.
                .safeAreaBar(edge: .bottom) {
                    HStack(spacing: 8) {
                        Button {
                            var rng = SystemRandomNumberGenerator()
                            doc.randomise(using: &rng)
                        } label: {
                            Label("Randomise", systemImage: "dice")
                        }
                        .controlSize(.large)
                        .help("Pick a random background and icon")
                        Button(action: attemptSave) {
                            Label("Save", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glassProminent)
                        .controlSize(.large)
                        .keyboardShortcut("s", modifiers: .command)
                        // A bad name doesn't disable Save: pressing it shows the name error instead.
                        .disabled((try? preview.get()) == nil)
                        .help("Save the icons into a folder named after the icon (⌘S)")
                    }
                    .padding(14)
                }
                .navigationSplitViewColumnWidth(min: 280, ideal: 300)
                .toolbar(removing: .sidebarToggle)
        } detail: {
            PreviewPane(doc: $doc, preview: preview)
        }
        // No title text and no toolbar strip, so the canvas runs to the top; the traffic lights stay.
        .navigationTitle("")
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .fileImporter(isPresented: $choosingFolder, allowedContentTypes: [.folder]) { result in
            switch result {
            case .success(let parent):
                do {
                    let folder = try IconExporter.destination(for: doc, in: parent)
                    if try IconExporter.needsReplacing(folder) { folderToReplace = folder } else { save(to: folder) }
                } catch {
                    errorMessage = error.localizedDescription
                }
            case .failure(let error):
                errorMessage = error.localizedDescription
            }
        }
        .fileDialogMessage("Choose where to save the “\(doc.name)” folder")
        .fileDialogConfirmationLabel("Save Here")
        .confirmationDialog("Replace the earlier export?", isPresented: isSet($folderToReplace),
                            presenting: folderToReplace) { folder in
            Button("Replace", role: .destructive) { folderToReplace = nil; save(to: folder) }
            Button("Cancel", role: .cancel) { folderToReplace = nil }
        } message: { folder in
            Text("A folder named “\(folder.lastPathComponent)” already exists in \(folder.deletingLastPathComponent().lastPathComponent). It will be replaced with the new icons.")
        }
        .alert("Something went wrong", isPresented: isSet($errorMessage)) {
            Button("OK") { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    /// Asks for a folder, or, while the name can't be a folder name, shows its error and puts the cursor there.
    private func attemptSave() {
        nameError.saveAttempted()
        if (try? IconExporter.folderName(for: doc)) == nil { nameFocused = true } else { choosingFolder = true }
    }

    private func save(to folder: URL) {
        do {
            try IconExporter.export(doc, to: folder)
            NSWorkspace.shared.activateFileViewerSelecting([folder])
        } catch {
            errorMessage = "Couldn't save the icons: \(error.localizedDescription)"
        }
    }

    /// True while `value` is set; dismissing clears it.
    private func isSet<T>(_ value: Binding<T?>) -> Binding<Bool> {
        Binding(get: { value.wrappedValue != nil }, set: { if !$0 { value.wrappedValue = nil } })
    }
}
