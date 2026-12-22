// GroupPicker.swift
// QuickPane's "Pin to Quick Pane" picker: one choice per group plus "New group...", then Pin or Cancel.
// Exists to reproduce GroupPickerWindow.xaml for the Pin to QuickPane menu items.
// Defines: GroupPicker, GroupPickerView
// Notes: docs/notes/app/Sources/OpenFiles/Sidebar/GroupPicker.swift.md
import AppKit

enum GroupPicker {
    static func show(pinning targets: [URL], window: NSWindow?) {
        guard let first = targets.first else { return }
        let alert = NSAlert()
        alert.messageText = "Pin to QuickPane"
        alert.informativeText = targets.count == 1 ? first.path : "\(targets.count) items"
        alert.addButton(withTitle: "Pin")
        alert.addButton(withTitle: "Cancel")
        let picker = GroupPickerView(groups: GroupStore.shared.groups)
        alert.accessoryView = picker
        alert.window.initialFirstResponder = picker.initialResponder
        let finish: @MainActor @Sendable (NSApplication.ModalResponse) -> Void = { response in
            guard response == .alertFirstButtonReturn else { return }
            do {
                let group = try picker.chosenGroup ?? GroupStore.shared.createGroup(named: picker.newGroupName)
                try GroupStore.shared.addPins(targets, to: group)
            } catch {
                ErrorAlert.show(operation: "Pin", path: first.path, error: error, window: window)
            }
        }
        if let window {
            alert.beginSheetModal(for: window, completionHandler: finish)
        } else {
            finish(alert.runModal())
        }
    }
}

/// The picker's radio buttons and the new group name field.
final class GroupPickerView: NSView {
    private let groups: [PinnedGroup]
    private var groupButtons: [NSButton] = []
    private let newGroupButton = NSButton(radioButtonWithTitle: "New group...", target: nil, action: nil)
    private let nameField = NSTextField()

    /// The chosen existing group, or nil when "New group..." is chosen.
    var chosenGroup: PinnedGroup? {
        groupButtons.firstIndex { $0.state == .on }.map { groups[$0] }
    }

    var newGroupName: String {
        nameField.stringValue
    }

    var initialResponder: NSView {
        groups.isEmpty ? nameField : (groupButtons.first ?? nameField)
    }

    init(groups: [PinnedGroup]) {
        self.groups = groups
        super.init(frame: .zero)
        let stack = NSStackView()
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 6
        for group in groups {
            let button = NSButton(radioButtonWithTitle: group.name, target: self, action: #selector(choiceChanged(_:)))
            groupButtons.append(button)
            stack.addArrangedSubview(button)
        }
        newGroupButton.target = self
        newGroupButton.action = #selector(choiceChanged(_:))
        stack.addArrangedSubview(newGroupButton)
        nameField.placeholderString = "Group name"
        stack.addArrangedSubview(nameField)
        // QuickPane checks the first group, or "New group..." when there are none.
        (groupButtons.first ?? newGroupButton).state = .on
        nameField.isEnabled = groups.isEmpty
        stack.translatesAutoresizingMaskIntoConstraints = false
        addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: topAnchor),
            stack.leadingAnchor.constraint(equalTo: leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor),
            nameField.widthAnchor.constraint(equalToConstant: 260),
        ])
        frame = NSRect(origin: .zero, size: NSSize(width: 260, height: stack.fittingSize.height))
    }

    required init?(coder: NSCoder) {
        return nil
    }

    @objc private func choiceChanged(_ sender: NSButton) {
        nameField.isEnabled = sender === newGroupButton
        if nameField.isEnabled { window?.makeFirstResponder(nameField) }
    }
}
