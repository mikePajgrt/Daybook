import DaybookCore
import SwiftUI

/// Creates a category or changes its name, symbol, colour and whether it is hidden. Says where categories are kept.
struct CategoryEditorView: View {
    @Environment(CategoryModel.self) private var categories
    @Bindable var editor: CategoryEditorModel
    let onClose: () -> Void

    @FocusState private var nameFocused: Bool
    /// The question before deleting the category being edited.
    @State private var asksDelete = false

    private static let colorSectionID = "color"

    var body: some View {
        NavigationStack {
            ScrollViewReader { reader in
                Form {
                    if categories.syncState == .notSaved {
                        Section { CategoryNotSavedNotice() }
                            .listRowBackground(Theme.ground)
                    }
                    Section {
                        HStack(spacing: 10) {
                            // The symbol as it will stand beside the name, in the chosen colour.
                            Image(systemName: editor.symbol)
                                .foregroundStyle(editor.color.map(Theme.line) ?? Theme.ink)
                                .accessibilityHidden(true)
                            TextField("Název", text: $editor.name,
                                      prompt: Text("Například Sport").foregroundStyle(Theme.secondaryInk))
                                .focused($nameFocused)
                                .submitLabel(.done)
                        }
                    } header: {
                        Text("Název")
                    } footer: {
                        if editor.problems.contains(.duplicate) {
                            Label(CategoryText.problem(.duplicate), systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                        }
                    }
                    .listRowBackground(Theme.ground)

                    Section {
                        CategorySymbolGrid(selection: $editor.symbol, choices: editor.symbolChoices)
                    } header: {
                        Text("Symbol")
                    }
                    .listRowBackground(Theme.ground)

                    Section {
                        CalendarColorPicker(optionalColor: $editor.color)
                        // Reads as off and cannot be switched while "Bez barvy" is chosen; the stored choice is kept.
                        Toggle(isOn: Binding(get: { editor.color != nil && editor.overridesCalendarColor },
                                             set: { editor.overridesCalendarColor = $0 })) {
                            // The screen's ink is set explicitly, so a disabled label is stepped back by hand.
                            Text("Šrafovat čáru barvou kategorie")
                                .foregroundStyle(editor.color == nil ? Theme.secondaryInk : Theme.ink)
                        }
                            .switchTint()
                            .disabled(editor.color == nil)
                    } header: {
                        Text("Barva")
                    } footer: {
                        Text("Názvy událostí s touto kategorií se píšou její barvou. Se šrafováním se čára a výplň událostí střídají v barvě kalendáře a kategorie.")
                    }
                    .listRowBackground(Theme.ground)
                    .id(Self.colorSectionID)

                    Section {
                        TextField("Prefixy", text: $editor.prefixesText,
                                  prompt: Text("Kuba:; Ema:").foregroundStyle(Theme.secondaryInk))
                            .autocorrectionDisabled()
                            #if os(iOS)
                            .textInputAutocapitalization(.never)
                            #endif
                            .accessibilityHint("Prefixy oddělte středníkem.")
                        if !editor.prefixes.isEmpty {
                            // The list as it will be stored, so trimming and dropped duplicates are visible.
                            Text(CategoryText.prefixList(editor.prefixes))
                                .font(.callout)
                                .foregroundStyle(Theme.secondaryInk)
                        }
                        ForEach(editor.prefixConflicts, id: \.self) { conflict in
                            Label(CategoryText.prefixConflict(conflict), systemImage: "exclamationmark.triangle.fill")
                                .foregroundStyle(.red)
                        }
                    } header: {
                        Text("Automatické zařazení")
                    } footer: {
                        Text("Nová událost nebo událost s novým názvem, která ještě nemá kategorii, dostane tuto kategorii, když její název začíná některým z prefixů. Prefixy oddělte středníkem.")
                            .foregroundStyle(Theme.secondaryInk)
                    }
                    .listRowBackground(Theme.ground)

                    Section {
                        // The eye shows the state: open while the category's events show, closed while hidden.
                        Toggle(isOn: $editor.isHidden) {
                            Label("Skrytá", systemImage: editor.isHidden ? "eye.slash" : "eye")
                        }
                        .switchTint()
                    } footer: {
                        Text("Události s touto kategorií se v kalendáři nezobrazují. Ukážete je tlačítkem s okem v liště, hledání je najde vždy.")
                    }
                    .listRowBackground(Theme.ground)

                    Section {
                        // Not being saved is said at the top instead.
                        if categories.syncState != .notSaved {
                            Label(CategoryText.sync(categories.syncState), systemImage: CategoryText.syncSymbol(categories.syncState))
                                .foregroundStyle(Theme.ink)
                        }
                    } header: {
                        Text("Ukládání")
                    } footer: {
                        Text("Kategorie vidíte jen vy. Do událostí se nezapisují, ostatní účastníci ani jiné aplikace je neuvidí.")
                    }
                    .listRowBackground(Theme.ground)

                    if case .edit(let category) = editor.mode {
                        Section {
                            Button("Smazat kategorii…", systemImage: "trash", role: .destructive) { asksDelete = true }
                                .foregroundStyle(.red)
                                // The question hangs on the button that asked.
                                .confirmationDialog(Text("Smazat kategorii „\(category.name)“?"), isPresented: $asksDelete,
                                                    titleVisibility: .visible) {
                                    Button("Smazat kategorii", role: .destructive) {
                                        categories.delete(category)
                                        onClose()
                                    }
                                    Button("Ponechat", role: .cancel) {}
                                } message: {
                                    Text(CategoryText.deleteMessage(categories.eventCount(of: category)))
                                }
                        }
                        .listRowBackground(Theme.ground)
                    }
                }
                .formStyle(.grouped)
                // After the first layout pass: in an iPad form sheet a scroll on appear comes too early and is lost.
                .task {
                    guard editor.focus == .color else { return }
                    try? await Task.sleep(for: .milliseconds(300))
                    reader.scrollTo(Self.colorSectionID, anchor: .top)
                }
            }
            .themeTint(Theme.controlInk)
            .scrollContentBackground(.hidden)
            .background(Theme.rail)
            .themeForeground(Theme.ink)
            .navigationTitle(editor.isNew ? "Nová kategorie" : "Upravit kategorii")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Zrušit", action: onClose)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(editor.isNew ? "Vytvořit" : "Uložit") {
                        if categories.save(editor) { onClose() }
                    }
                    .disabled(!editor.canSave)
                }
            }
        }
        .alert(editor.isNew ? "Kategorii se nepodařilo vytvořit" : "Kategorii se nepodařilo změnit",
               isPresented: Binding(get: { editor.errorMessage != nil }, set: { if !$0 { editor.errorMessage = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(editor.errorMessage ?? "")
        }
        .onAppear { if editor.isNew || editor.focus == .name { nameFocused = editor.isNew } }
        #if os(macOS)
        .frame(minWidth: 420, idealWidth: 460, minHeight: 520)
        #endif
    }
}
