import SwiftUI

struct ShareActivitySheet: View {
    @Environment(AccountSession.self) private var account
    @Environment(SocialCenter.self) private var social
    @Environment(\.dismiss) private var dismiss

    let navigationTitle: String
    let signInDetail: String
    let localActivityId: String
    let kind: String
    let title: String
    let summary: String
    let performedAt: Date

    @State private var errorMessage: String?
    @State private var sharingID: UUID?
    @State private var isSigningIn = false

    init(session: WorkoutSession) {
        navigationTitle = "Share workout"
        signInDetail = "Shared workouts go only to your trainer or athletes."
        localActivityId = session.id.uuidString.lowercased()
        kind = session.activityKind.rawValue
        title = String(session.name.prefix(120))
        summary = WorkoutFormatting.shareSummary(for: session)
        performedAt = session.endedAt ?? session.startedAt
    }

    init(
        navigationTitle: String,
        signInDetail: String,
        localActivityId: String,
        kind: String,
        title: String,
        summary: String,
        performedAt: Date
    ) {
        self.navigationTitle = navigationTitle
        self.signInDetail = signInDetail
        self.localActivityId = localActivityId
        self.kind = kind
        self.title = title
        self.summary = summary
        self.performedAt = performedAt
    }

    private var people: [SocialPerson] {
        let trainers = social.overview?.trainers ?? []
        let clients = social.overview?.clients ?? []
        return trainers + clients
    }

    var body: some View {
        NavigationStack {
            Group {
                if account.user == nil {
                    ContentUnavailableView {
                        Label("Sign in to share", systemImage: "person.crop.circle")
                    } description: {
                        Text(signInDetail)
                    } actions: {
                        Button("Continue with Google") {
                            Task {
                                isSigningIn = true
                                errorMessage = await account.signInWithGoogle()
                                if account.user != nil {
                                    await social.refresh(account: account)
                                }
                                isSigningIn = false
                            }
                        }
                        .buttonStyle(.gymBroGlass)
                        .disabled(isSigningIn)
                    }
                } else if people.isEmpty {
                    ContentUnavailableView(
                        "Nobody to share with yet",
                        systemImage: "person.2",
                        description: Text("Join a trainer or invite an athlete from the People tab.")
                    )
                } else {
                    List(people, id: \.linkId) { person in
                        Button {
                            Task { await share(with: person) }
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(person.displayName)
                                        .font(.headline)
                                    Text(LocalizedStringKey(person.isTrainer ? "Trainer" : "Athlete"))
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if sharingID == person.id {
                                    ProgressView()
                                }
                            }
                        }
                        .disabled(sharingID != nil)
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let errorMessage {
                    GymBroErrorBanner(message: errorMessage)
                        .padding()
                }
            }
        }
        .task {
            guard account.user != nil else { return }
            await social.refresh(account: account)
        }
        .presentationDetents([.medium, .large])
    }

    private func share(with person: SocialPerson) async {
        sharingID = person.id
        errorMessage = await social.shareSummary(
            with: person,
            localActivityId: localActivityId,
            kind: kind,
            title: title,
            summary: summary,
            performedAt: performedAt,
            account: account
        )
        sharingID = nil
        if errorMessage == nil {
            dismiss()
        }
    }
}
