import AVFoundation
import AVKit
import Observation
import SwiftUI
import UIKit

struct AccountView: View {
    @Bindable var model: StudioModel
    @State private var isRegistering = false
    @State private var email = ""
    @State private var password = ""
    @State private var fullName = ""
    @State private var phone = ""
    @State private var currentPassword = ""
    @State private var newPassword = ""
    @State private var deletePassword = ""
    @State private var deleteConfirmation = ""
    @State private var showDeleteAccount = false

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 6) {
                    BrandLogoView(size: 72)
                    Text(AppConfig.displayName).font(.title3.weight(.semibold))
                    Text(AppConfig.locationLine)
                        .font(.caption)
                        .foregroundStyle(Color.studioMutedForeground)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Customer Tier").font(.headline).foregroundStyle(Color.studioBackground)
                        Spacer()
                        TierBadge(tier: model.customerTier, onDark: true)
                    }
                    if let roles = model.session?.roles, !roles.isEmpty {
                        Text("API Role: \(roles.joined(separator: ", "))")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.navyGold)
                    }
                    Text("Free accounts can view public galleries and previews. Member and paid access is shown on this account after you sign in.")
                        .font(.caption)
                        .foregroundStyle(Color.navyMuted)
                }
                .padding(16)
                .background(Color.navyBackground)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                if model.session == nil {
                    authCard
                } else {
                    signedInCard
                    if !model.managedUsers.isEmpty {
                        adminCard
                    }
                }
            }
            .padding(16)
        }
        .onChange(of: model.session?.userId) { _, _ in
            fullName = model.session?.fullName ?? ""
            phone = model.session?.phone ?? ""
        }
        .onAppear {
            fullName = model.session?.fullName ?? ""
            phone = model.session?.phone ?? ""
        }
    }

    private var authCard: some View {
        StudioCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(isRegistering ? "Create account" : "Sign in")
                    .font(.headline)
                TextField("Email", text: $email)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.emailAddress)
                    .textFieldStyle(.roundedBorder)
                SecureField("Password", text: $password)
                    .textFieldStyle(.roundedBorder)
                if isRegistering {
                    TextField("Full name", text: $fullName)
                        .textFieldStyle(.roundedBorder)
                }
                GoldButton(title: isRegistering ? "Create Account" : "Sign In", isBusy: model.isAuthBusy) {
                    Task {
                        if isRegistering {
                            await model.register(fullName: fullName, email: email, password: password)
                        } else {
                            await model.login(email: email, password: password)
                        }
                    }
                }
                Button(isRegistering ? "Already have an account?" : "Create an account") {
                    isRegistering.toggle()
                }
                .font(.subheadline)
                .frame(maxWidth: .infinity)
            }
            .padding(16)
        }
    }

    private var signedInCard: some View {
        StudioCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(model.session?.fullName.nilIfEmpty ?? "Your account").font(.headline)
                Text(model.session?.email ?? "")
                    .font(.subheadline)
                    .foregroundStyle(Color.studioMutedForeground)
                TextField("Full name", text: $fullName)
                    .textFieldStyle(.roundedBorder)
                TextField("Phone", text: $phone)
                    .keyboardType(.phonePad)
                    .textFieldStyle(.roundedBorder)
                GoldButton(title: "Save profile", isBusy: model.isAuthBusy) {
                    Task { await model.updateProfile(fullName: fullName, phone: phone) }
                }
                SecureField("Current password", text: $currentPassword)
                    .textFieldStyle(.roundedBorder)
                SecureField("New password", text: $newPassword)
                    .textFieldStyle(.roundedBorder)
                Button("Update password") {
                    Task { await model.updatePassword(current: currentPassword, newPassword: newPassword) }
                }
                .frame(maxWidth: .infinity)
                Button("Sync account") {
                    Task { await model.refreshAll() }
                }
                .frame(maxWidth: .infinity)
                Button("Sign out", role: .destructive) {
                    Task { await model.logout() }
                }
                .frame(maxWidth: .infinity)
                Button("Delete Account", role: .destructive) {
                    deletePassword = ""
                    deleteConfirmation = ""
                    showDeleteAccount = true
                }
                .frame(maxWidth: .infinity)
            }
            .padding(16)
        }
        .sheet(isPresented: $showDeleteAccount) {
            DeleteAccountSheet(
                password: $deletePassword,
                confirmation: $deleteConfirmation,
                isBusy: model.isAuthBusy
            ) {
                Task {
                    await model.deleteAccount(confirmation: deleteConfirmation, password: deletePassword)
                    if model.session == nil {
                        showDeleteAccount = false
                    }
                }
            }
        }
    }

    private var adminCard: some View {
        StudioCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Studio users").font(.headline)
                ForEach(model.managedUsers) { user in
                    AdminUserRow(user: user, model: model)
                    Divider()
                }
            }
            .padding(16)
        }
    }
}

private struct DeleteAccountSheet: View {
    @Binding var password: String
    @Binding var confirmation: String
    let isBusy: Bool
    let onDelete: () -> Void
    @Environment(\.dismiss) private var dismiss

    private var canDelete: Bool {
        confirmation.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "delete"
            && !password.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !isBusy
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("This permanently deletes your account, membership access, and profile. This cannot be undone.")
                    .font(.subheadline)
                    .foregroundStyle(Color.studioMutedForeground)
                SecureField("Password", text: $password)
                    .textFieldStyle(.roundedBorder)
                TextField("Type delete to confirm", text: $confirmation)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                GoldButton(title: "Permanently delete", isBusy: isBusy) {
                    onDelete()
                }
                .disabled(!canDelete)
                .opacity(canDelete ? 1 : 0.5)
                Spacer()
            }
            .padding(16)
            .navigationTitle("Delete account")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

private struct AdminUserRow: View {
    let user: ManagedUser
    @Bindable var model: StudioModel
    @State private var roleText: String
    @State private var membership: Bool
    @State private var tier: CustomerTier

    init(user: ManagedUser, model: StudioModel) {
        self.user = user
        self.model = model
        _roleText = State(initialValue: user.roles.joined(separator: ", "))
        _membership = State(initialValue: user.membership)
        _tier = State(initialValue: user.tier)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(user.fullName.isEmpty ? user.email : user.fullName).font(.subheadline.weight(.semibold))
            Text(user.email).font(.caption).foregroundStyle(Color.studioMutedForeground)
            TextField("Roles, comma separated", text: $roleText)
                .textFieldStyle(.roundedBorder)
            Toggle("Membership", isOn: $membership)
            Picker("Tier", selection: $tier) {
                ForEach(CustomerTier.allCases) { item in
                    Text(item.displayName).tag(item)
                }
            }
            .pickerStyle(.segmented)
            Button("Save user") {
                let roles = roleText.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                Task { await model.updateUser(id: user.id, roles: roles, membership: membership, tier: tier) }
            }
            .font(.subheadline.weight(.semibold))
        }
    }
}

struct VideoPlayerSheet: View {
    let item: VideoPlaybackItem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var model: PlaybackModel?

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                ZStack {
                    Color.black
                    if let model {
                        PlayerController(player: model.player)
                        if let message = model.failureMessage {
                            Text(message)
                                .font(.footnote)
                                .multilineTextAlignment(.center)
                                .foregroundStyle(.white)
                                .padding()
                        }
                    } else {
                        ProgressView().tint(.white)
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: 12))

                Text(item.title).font(.title3.weight(.bold))
                if !item.summary.isEmpty {
                    Text(item.summary).foregroundStyle(Color.studioMutedForeground)
                }
                if item.allowDownload {
                    if let drive = item.googleDriveUrl, let url = URL(string: drive) {
                        GoldButton(title: "Download from Google Drive") { openURL(url) }
                    } else if let dropbox = item.dropboxUrl, let url = URL(string: dropbox) {
                        GoldButton(title: "Download from Dropbox") { openURL(url) }
                    }
                }
                Spacer()
            }
            .padding()
            .navigationTitle("Now Playing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                if model == nil {
                    model = PlaybackModel(urlString: item.videoUrl, token: SessionStore.shared.session?.accessToken)
                }
                model?.play()
            }
            .onDisappear {
                model?.stop()
            }
        }
    }
}

private struct PlayerController: UIViewControllerRepresentable {
    let player: AVPlayer

    func makeUIViewController(context: Context) -> AVPlayerViewController {
        let controller = AVPlayerViewController()
        controller.player = player
        controller.showsPlaybackControls = true
        controller.videoGravity = .resizeAspect
        controller.allowsPictureInPicturePlayback = true
        return controller
    }

    func updateUIViewController(_ controller: AVPlayerViewController, context: Context) {
        if controller.player !== player {
            controller.player = player
        }
    }
}

@MainActor
@Observable
private final class PlaybackModel {
    let player: AVPlayer
    var failureMessage: String?
    private var statusObservation: NSKeyValueObservation?

    init(urlString: String, token: String?) {
        guard let url = URL(string: urlString) ?? URL(string: urlString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? "") else {
            player = AVPlayer()
            failureMessage = "This video address is invalid."
            return
        }
        var options: [String: Any] = [:]
        if let token, !token.isEmpty {
            options["AVURLAssetHTTPHeaderFieldsKey"] = ["Authorization": "Bearer \(token)"]
        }
        let asset = AVURLAsset(url: url, options: options)
        let item = AVPlayerItem(asset: asset)
        player = AVPlayer(playerItem: item)
        statusObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            Task { @MainActor in
                if item.status == .failed {
                    let raw = item.error?.localizedDescription ?? ""
                    if raw.localizedCaseInsensitiveContains("requested URL was not found") {
                        self?.failureMessage = "This video is not available on the server yet."
                    } else {
                        self?.failureMessage = raw.isEmpty ? "This video could not be played." : raw
                    }
                }
            }
        }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .moviePlayback)
        try? AVAudioSession.sharedInstance().setActive(true)
    }

    func play() {
        player.play()
    }

    func stop() {
        player.pause()
        player.replaceCurrentItem(with: nil)
        statusObservation = nil
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
