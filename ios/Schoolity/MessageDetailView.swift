import SwiftUI
import QuickLook

/// One district message on its own screen: who sent it and when above the
/// subject, the message text, then its attachments. The inbox pushes this
/// screen instead of opening the message as a disclosure inside the list.
struct MessageDetailView: View {
    @Environment(AppStore.self) private var store
    @State private var previewURL: URL?
    @State private var pendingDownload: String?
    @State private var downloadError: String?
    @State private var fetchedLinks: [MessageLink] = []

    let message: SchoolEvent

    /// The listing's links, or the body's own links when the listing kept only
    /// the words of the message.
    private var links: [MessageLink] {
        if let links = message.links, !links.isEmpty { return links }
        return fetchedLinks
    }

    private var subject: String {
        message.title.isEmpty ? "Untitled message" : message.title
    }

    var body: some View {
        let body = bodyText
        // A message whose words carry no link at all lists every address, so a
        // link the body no longer names is still reachable.
        let linked = body.text.runs.contains { $0.link != nil }
        let orphans = linked ? body.unmatched : links
        List {
            Section {
                if let author = message.author, !author.isEmpty {
                    LabeledContent("From", value: author)
                }
                if !message.date.isEmpty {
                    LabeledContent("Date", value: message.date)
                }
            }

            Section {
                // No whole-text foreground style and no text selection: both
                // hide a link's color and take the tap that would open it.
                Text(body.text)
                    .font(.body)
                    .tint(SchoolityStyle.accent)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.vertical, 2)
            } header: {
                Text(subject)
                    .font(SchoolityText.cardTitle)
                    .foregroundStyle(SchoolityPalette.ink)
                    .textCase(nil)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }

            if !orphans.isEmpty {
                Section("Links") {
                    ForEach(orphans) { link in
                        linkRow(link)
                    }
                }
            }

            if let attachments = message.attachments, !attachments.isEmpty {
                Section("Attachments") {
                    ForEach(attachments) { attachment in
                        attachmentRow(attachment)
                    }
                }
            }
        }
        .schoolityList()
        .navigationTitle("Message")
        .schoolityNavigationChrome()
        .quickLookPreview($previewURL)
        // The parser now keeps a message's links with its words. Only a message
        // that arrives without them asks the district for its body.
        .task {
            guard message.bodyParts == nil, message.links?.isEmpty != false,
                  let id = message.id, !id.isEmpty else { return }
            fetchedLinks = await store.links(forMessage: id)
        }
        .alert("Download failed", isPresented: Binding(get: { downloadError != nil }, set: { if !$0 { downloadError = nil } })) {
            Button("OK") { downloadError = nil }
        } message: {
            Text(downloadError ?? "Try downloading this file again.")
        }
    }

    /// The message text with the district's links attached to the words they
    /// sit on. A label the body no longer contains becomes a link row instead,
    /// so an address is never dropped.
    private var bodyText: (text: AttributedString, unmatched: [MessageLink]) {
        if let parts = message.bodyParts {
            var text = AttributedString("")
            var displayed = Set<String>()
            for part in parts {
                var run = AttributedString(part.text)
                if let href = part.href, let url = MessageLink(title: part.text, href: href).url {
                    run.link = url
                    run.foregroundColor = .blue
                    run.underlineStyle = .single
                    displayed.insert(href)
                }
                text.append(run)
            }
            return (text, links.filter { !displayed.contains($0.href) })
        }
        var text = AttributedString(message.detail.isEmpty ? "This message has no text." : message.detail)
        var unmatched: [MessageLink] = []
        for link in links {
            guard let url = link.url, !link.title.isEmpty,
                  let range = text.range(of: link.title, options: .caseInsensitive) else {
                unmatched.append(link)
                continue
            }
            text[range].link = url
            text[range].foregroundColor = .blue
            text[range].underlineStyle = .single
        }
        return (text, unmatched)
    }

    /// A link row: the district's words with its address, tappable when the
    /// address points at the web and readable when it does not.
    @ViewBuilder
    private func linkRow(_ link: MessageLink) -> some View {
        if let url = link.url {
            Link(destination: url) {
                linkLabel(title: link.title, detail: url.absoluteString)
            }
        } else {
            linkLabel(title: link.title, detail: link.href)
        }
    }

    private func linkLabel(title: String, detail: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title.isEmpty ? detail : title)
                .font(.subheadline)
                .foregroundStyle(Color.blue)
                .underline()
                .fixedSize(horizontal: false, vertical: true)
            Text(detail)
                .font(SchoolityText.caption)
                .foregroundStyle(SchoolityPalette.muted)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }

    private func attachmentRow(_ attachment: MailAttachment) -> some View {
        Button {
            download(attachment)
        } label: {
            HStack(spacing: 12) {
                IconTile(symbol: "paperclip", size: 32, background: .field)
                Text(attachment.filename)
                    .font(.subheadline)
                    .foregroundStyle(SchoolityPalette.ink)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 8)
                if pendingDownload == attachment.id {
                    ProgressView().accessibilityLabel("Downloading")
                } else {
                    Image(systemName: "arrow.down.circle")
                        .font(.body)
                        .foregroundStyle(SchoolityPalette.muted)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(pendingDownload != nil || attachment.id.isEmpty || (message.id ?? "").isEmpty)
        .accessibilityHint("Download attachment, then preview or share")
    }

    private func download(_ attachment: MailAttachment) {
        guard pendingDownload == nil,
              let messageID = message.id, !messageID.isEmpty,
              !attachment.id.isEmpty else { return }
        pendingDownload = attachment.id
        Task {
            defer { pendingDownload = nil }
            do {
                previewURL = try await store.download(id: attachment.id, filename: attachment.filename, messageID: messageID)
            } catch {
                guard !PortalFailure.isCancellation(error) else { return }
                downloadError = error.localizedDescription
            }
        }
    }
}
