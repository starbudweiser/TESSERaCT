import DiskTools
import SwiftUI
import UniformTypeIdentifiers
import VMCore

/// The form for a BeOS 5 machine: the user's own CD, and a disk to install it on. The PC around them is
/// the one BeOS knows, so there is nothing else to choose.
struct BeOSMachineForm: View {
    @Binding var source: NewMachineSource
    let onReady: (VirtualMachine, Bool) -> Void

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var media: URL?
    @State private var mediaProblem: String?
    @State private var volumeName = ""
    @State private var name = ""
    @State private var hasEditedName = false
    @State private var diskGigabytes = 4
    @State private var startsWhenReady = true

    private static let diskRange = 1...64
    /// What BeOS needs to be told, in its Terminal, to draw in colour on a card it doesn't know.
    private static let colourCommands = """
        mkdir -p ~/config/settings/kernel/drivers
        echo "mode 1024 768 16" > ~/config/settings/kernel/drivers/vesa
        """

    var body: some View {
        VStack(spacing: 0) {
            Form {
                sourceSection
                installSection
                Section("Hardware") {
                    DiskSizeRow(gigabytes: $diskGigabytes, range: Self.diskRange)
                    Toggle("Start when ready", isOn: $startsWhenReady)
                }
            }
            .formStyle(.grouped)
            .scrollBounceBehavior(.basedOnSize)

            Divider()
            FormButtons(problem: nameProblem ?? diskProblem, canCreate: canCreate, create: create)
        }
        .frame(maxHeight: .infinity)
        .onAppear { suggestName() }
    }

    private var sourceSection: some View {
        Section {
            NewMachineSourcePicker(selection: $source)
            LabeledContent("BeOS 5 CD") {
                HStack {
                    if let media {
                        Text(verbatim: media.lastPathComponent).lineLimit(1).truncationMode(.middle)
                    }
                    Button("Choose CD Image…") { chooseDisc() }
                }
            }
            TextField("Name", text: nameBinding)
        } footer: {
            if model.qemuProvider?.canRunBeOS != true {
                Text("This copy of TESSERaCT was built without the x86 QEMU that BeOS runs on.").foregroundStyle(.red)
            } else if let mediaProblem {
                Text(mediaProblem).foregroundStyle(.red)
            } else if media != nil {
                Text("Found “\(volumeName)” for Intel processors.")
            } else {
                Text("Choose an image of your BeOS 5 CD for Intel processors (ISO, Toast, BIN or IMG). BeOS runs on an emulated PC, without guest tools or shared folders.")
            }
        }
    }

    private var installSection: some View {
        Section {
            Text("In BeOS, open the BeOS volume, then apps and Installer. Click Begin, Go Ahead, then Initialize each time you are asked. Answer No to the boot manager, then choose Restart in the Be menu.")
            VStack(alignment: .leading, spacing: 6) {
                Text("For colour and a larger screen, type these two lines in BeOS's Terminal, then restart:")
                Text(verbatim: Self.colourCommands)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
            }
        } header: {
            Text("Once BeOS Is Running")
        }
    }

    private func chooseDisc() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = ["iso", "toast", "bin", "img", "cdr"].compactMap { UTType(filenameExtension: $0) }
        panel.message = String(localized: "Choose an image of your BeOS 5 CD for Intel processors.")
        panel.prompt = String(localized: "Choose")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task {
            do {
                let layout = try await Task.detached(priority: .userInitiated) { try BeOSMedia.inspect(url) }.value
                media = url
                volumeName = layout.volumeName
                mediaProblem = nil
            } catch {
                media = nil
                mediaProblem = error.localizedDescription
            }
        }
    }

    private var nameBinding: Binding<String> {
        Binding(get: { name }, set: { newValue in
            name = newValue
            hasEditedName = true
        })
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var nameProblem: String? {
        if trimmedName.isEmpty { return nil }
        return model.isNameTaken(trimmedName) ? String(localized: "That name is already in use.") : nil
    }

    private var diskProblem: String? {
        DiskSizeRow.problem(with: diskGigabytes, in: Self.diskRange)
    }

    private var canCreate: Bool {
        model.qemuProvider?.canRunBeOS == true && media != nil && !trimmedName.isEmpty && nameProblem == nil && diskProblem == nil
    }

    private func suggestName() {
        guard !hasEditedName else { return }
        var candidate = "BeOS"
        var counter = 2
        while model.isNameTaken(candidate) {
            candidate = "BeOS \(counter)"
            counter += 1
        }
        name = candidate
    }

    private func create() {
        guard canCreate, let media else { return }
        let request = BeOSInstallRequest(
            name: trimmedName, media: media, diskCapacity: UInt64(max(diskGigabytes, 0)) * HostResources.gibibyte
        )
        let startsWhenReady = startsWhenReady
        model.create(request, onReady: { machine in
            onReady(machine, startsWhenReady)
        })
        dismiss()
    }
}
