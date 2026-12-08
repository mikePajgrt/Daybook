import DaybookCore
import SwiftUI

extension EnvironmentValues {
    /// True inside the iPhone day sheet: an editor opened from there is shown on top of the sheet.
    @Entry var isInDaySheet = false
}

extension View {
    /// Makes the view open `event`'s detail: a popover on Mac and iPad, a sheet on iPhone.
    /// Touch: a tap opens it. Mac: a click marks the event (`AppModel.select`) at once, a double click opens it.
    func opensEventDetail(_ event: EventInfo) -> some View {
        modifier(EventDetailPresenter(event: event))
    }

    /// Opens `event`'s detail only when `enabled`; otherwise leaves the view as it is.
    @ViewBuilder func opensEventDetail(_ event: EventInfo, when enabled: Bool) -> some View {
        if enabled { opensEventDetail(event) } else { self }
    }
}

struct EventDetailPresenter: ViewModifier {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.isInDaySheet) private var isInDaySheet
    let event: EventInfo

    @State private var shows = false
    @State private var asksDelete = false

    private var compact: Bool { sizeClass == .compact }

    func body(content: Content) -> some View {
        content
            .contentShape(Rectangle())
            .modifier(OpenGesture(event: event, shows: $shows))
            .accessibilityAddTraits(.isButton)
            .accessibilityAddTraits(model.selectedEvent == event.key ? .isSelected : [])
            .accessibilityAction(named: Text("Otevřít podrobnosti")) { shows = true }
            // Mac and iPad: categories straight from the event, without opening it.
            .contextMenu {
                Button("Otevřít podrobnosti", systemImage: "info.circle") { shows = true }
                EventCategoryMenu(event: event)
            }
            .popover(isPresented: Binding(get: { shows && !compact }, set: { shows = $0 })) {
                detail(.popover)
            }
            .sheet(isPresented: Binding(get: { shows && compact }, set: { shows = $0 })) {
                NavigationStack { detail(.sheet) }
                    .presentationDetents([.medium, .large])
                    .presentationBackground(Theme.ground)
            }
            // A chosen search result (or a debug staging) asks the view showing its event to open it.
            .task(id: model.detailRequest?.id) {
                guard let request = model.detailRequest, request.key == event.key else { return }
                model.detailRequest = nil
                // Let the view switch settle first: a popover cannot attach to a view still moving in.
                if request.waitsForViewSwitch { try? await Task.sleep(for: .milliseconds(700)) }
                asksDelete = request.asksDelete
                shows = true
            }
    }

    private func detail(_ style: EventDetailView.Style) -> some View {
        EventDetailView(event: event, style: style,
                        onClose: { shows = false },
                        onEdit: edit,
                        asksDeleteAtStart: asksDelete)
            .environment(model)
            .environment(model.categoryModel)
    }

    /// Closes the detail, then opens the editor once the popover or sheet has gone,
    /// since one presentation cannot start while another is leaving.
    private func edit() {
        shows = false
        let inDaySheet = isInDaySheet
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            model.beginEditing(event, inDaySheet: inDaySheet)
        }
    }
}

/// How a pointer or a finger opens the event. Touch (iPhone, iPad, and the iPad app on a Mac): a tap opens it,
/// as before. Mac: the first click marks the event straight away, the second of a double click opens it;
/// VoiceOver's activation still opens it in one step.
private struct OpenGesture: ViewModifier {
    @Environment(AppModel.self) private var model
    let event: EventInfo
    @Binding var shows: Bool

    func body(content: Content) -> some View {
        #if os(macOS)
        content
            .pointerClicks { count, _ in
                model.select(event.key)
                if count == 2 { shows = true }
            }
            .accessibilityAction {
                model.select(event.key)
                shows = true
            }
        #else
        content.onTapGesture { shows = true }
        #endif
    }
}
