import Foundation
import Observation

@MainActor
@Observable
final class StudioModel {
    var isLoading = false
    var isAuthBusy = false
    var courses: [Course] = []
    var galleries: [Gallery] = []
    var events: [StudioEvent] = []
    var blogPosts: [BlogPost] = []
    var managedUsers: [ManagedUser] = []
    var membershipPlans: [MembershipPlan] = StudioModel.defaultPlans
    var selectedCourse: Course?
    var selectedGallery: Gallery?
    var galleryPrefersVideos = false
    var activeVideo: VideoPlaybackItem?
    var banner: String?
    var session: AuthSession?

    var customerTier: CustomerTier {
        guard let session else { return .free }
        let paidUnlock = courses.contains { $0.accessRequirement == .paid && $0.isUnlocked }
            || galleries.contains { $0.accessRequirement == .paid && $0.canView }
        if session.tier == .paid || paidUnlock { return .paid }
        if session.tier == .member || session.hasMembership { return .member }
        return .free
    }

    private let store = SessionStore.shared
    private let api = APIClient.shared

    init() {
        session = store.session
        api.tokenProvider = { [weak store] in store?.session?.accessToken }
        api.refreshHandler = { [weak self] in
            guard let self else { return false }
            return await self.refreshToken()
        }
    }

    func refreshAll() async {
        isLoading = true
        defer { isLoading = false }
        if session != nil {
            await refreshProfile()
        }
        await loadCourses()
        await loadGalleries()
        await loadEvents()
        await loadBlog()
        await loadPlans()
        if session?.isAdmin == true {
            await loadUsers()
        } else {
            managedUsers = []
        }
    }

    func login(email: String, password: String) async {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !password.isEmpty else {
            banner = "Please enter your email and password."
            return
        }
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            let data = try await api.sendJSON(
                path: "/api/v1/auth/login",
                method: "POST",
                body: LoginBody(email: trimmed, password: password),
                authorized: false
            )
            try adoptAuth(data, fallbackEmail: trimmed, fallbackName: "")
            banner = "Welcome back, \(session?.fullName.nilIfEmpty ?? trimmed) (\(session?.tier.displayName ?? "Free"))."
            await refreshAll()
        } catch {
            banner = error.localizedDescription
        }
    }

    func register(fullName: String, email: String, password: String) async {
        let name = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, !trimmed.isEmpty, password.count >= 8 else {
            banner = "Enter your name, valid email, and an 8+ character password."
            return
        }
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            let data = try await api.sendJSON(
                path: "/api/v1/auth/register",
                method: "POST",
                body: RegisterBody(email: trimmed, full_name: name, password: password),
                authorized: false
            )
            try adoptAuth(data, fallbackEmail: trimmed, fallbackName: name)
            banner = "Account created (\(session?.tier.displayName ?? "Free") tier)."
            await refreshAll()
        } catch {
            banner = error.localizedDescription
        }
    }

    func updateProfile(fullName: String, phone: String) async {
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            _ = try await api.sendJSON(
                path: "/api/v1/auth/profile",
                method: "PUT",
                body: ProfileBody(full_name: fullName.trimmingCharacters(in: .whitespacesAndNewlines), phone: phone.nilIfEmpty)
            )
            if var current = store.session {
                current.fullName = fullName.trimmingCharacters(in: .whitespacesAndNewlines)
                current.phone = phone.trimmingCharacters(in: .whitespacesAndNewlines)
                store.save(current)
                session = current
            }
            await refreshProfile()
            banner = "Profile updated."
        } catch {
            banner = error.localizedDescription
        }
    }

    func updatePassword(current: String, newPassword: String) async {
        guard newPassword.count >= 8 else {
            banner = "New password must be at least 8 characters."
            return
        }
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            _ = try await api.sendJSON(
                path: "/api/v1/auth/password",
                method: "PUT",
                body: PasswordBody(current_password: current, password: newPassword)
            )
            banner = "Password updated successfully."
        } catch {
            banner = error.localizedDescription
        }
    }

    func updateUser(id: String, roles: [String], membership: Bool, tier: CustomerTier) async {
        isAuthBusy = true
        defer { isAuthBusy = false }
        do {
            let data = try await api.sendJSON(
                path: "/api/v1/users/\(id)",
                method: "PUT",
                body: UserUpdateBody(roles: roles, membership: membership, tier: tier.rawValue.lowercased())
            )
            let parsed = try StudioMapper.user(from: data)
            banner = "Updated \(parsed.fullName.nilIfEmpty ?? parsed.email) (\(tier.displayName))."
            await refreshAll()
        } catch {
            banner = error.localizedDescription
        }
    }

    func logout() async {
        _ = try? await api.sendEmpty(path: "/api/v1/auth/logout")
        clearLocalAccount()
        banner = "Signed out."
    }

    func deleteAccount(confirmation: String, password: String) async {
        guard confirmation.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "delete" else {
            banner = "Type delete to confirm account deletion."
            return
        }
        let trimmedPassword = password.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPassword.isEmpty else {
            banner = "Enter your password to confirm account deletion."
            return
        }
        guard session != nil else {
            banner = "Sign in before deleting an account."
            return
        }
        isAuthBusy = true
        defer { isAuthBusy = false }

        let payloads: [Data?] = [
            try? JSONEncoder().encode(DeleteAccountBody(confirm: "delete", password: trimmedPassword, current_password: trimmedPassword)),
            try? JSONEncoder().encode(["confirm": "delete"]),
            try? JSONEncoder().encode(["password": trimmedPassword]),
            nil
        ]
        var lastMessage = "Account deletion could not be completed."
        for payload in payloads {
            do {
                _ = try await api.sendJSONData(path: "/api/v1/auth/account", method: "DELETE", body: payload)
                clearLocalAccount()
                banner = "Your account has been deleted."
                return
            } catch let error as APIError {
                if case .server(let code, let message) = error {
                    if !message.isEmpty { lastMessage = message }
                    if code == 400 || code == 422 { continue }
                }
                banner = error.localizedDescription
                return
            } catch {
                banner = error.localizedDescription
                return
            }
        }
        banner = lastMessage
    }

    private func clearLocalAccount() {
        store.clear()
        session = nil
        managedUsers = []
        selectedCourse = nil
        selectedGallery = nil
        activeVideo = nil
    }

    func openCourse(_ course: Course) async {
        selectedCourse = course
        if let detail = try? await api.getData(path: "/api/v1/courses/\(course.slug)"),
           let mapped = try? StudioMapper.course(from: detail) {
            selectedCourse = mapped
        }
    }

    func playLesson(_ course: Course, _ lesson: Lesson) async {
        let allowed = lesson.isPreview || customerTier.canAccess(course.accessRequirement, isUnlocked: course.isUnlocked)
        guard allowed else {
            banner = "This lesson requires \(course.accessRequirement.label.lowercased()) access on your account."
            return
        }
        do {
            let data = try await api.getData(path: "/api/v1/courses/\(course.id)/lessons/\(lesson.id)")
            let detail = try StudioMapper.lesson(from: data)
            guard let raw = detail.videoUrl, !detail.isGated else {
                banner = "This lesson is gated by your current tier (\(customerTier.displayName))."
                return
            }
            guard let url = await api.playableMediaURL(raw, bucket: "course-media") else {
                banner = "This lesson video is not available on the server yet."
                return
            }
            activeVideo = VideoPlaybackItem(
                title: detail.title,
                videoUrl: url,
                summary: detail.summary,
                isProtected: !detail.isPreview,
                googleDriveUrl: nil,
                dropboxUrl: nil,
                allowDownload: false
            )
        } catch {
            banner = error.localizedDescription
        }
    }

    func openGallery(_ gallery: Gallery, preferVideos: Bool = false) async {
        galleryPrefersVideos = preferVideos
        selectedGallery = gallery
        if let data = try? await api.getData(path: "/api/v1/galleries/\(gallery.slug)"),
           let mapped = try? StudioMapper.gallery(from: data) {
            selectedGallery = mapped
        }
    }

    func playVideo(_ gallery: Gallery, _ video: GalleryVideo) async {
        guard let raw = video.videoUrl, !raw.isEmpty else {
            banner = "A preview is not available for this video yet."
            return
        }
        guard let url = await api.playableMediaURL(raw, bucket: "gallery-videos") else {
            banner = "This video is not available on the server yet."
            return
        }
        let member = customerTier != .free
        activeVideo = VideoPlaybackItem(
            title: video.title,
            videoUrl: url,
            summary: gallery.description,
            isProtected: !member,
            googleDriveUrl: member ? (video.googleDriveUrl ?? gallery.googleDriveUrl) : nil,
            dropboxUrl: member ? (video.dropboxUrl ?? gallery.dropboxUrl) : nil,
            allowDownload: member
        )
    }

    func submitContact(name: String, email: String, topic: String, message: String) async {
        guard !name.isEmpty, !email.isEmpty, !message.isEmpty else {
            banner = "Please fill out your name, email, and message."
            return
        }
        do {
            _ = try await api.sendJSON(
                path: "/api/v1/content/contact",
                method: "POST",
                body: ContactBody(name: name, email: email, message: message, topic: topic),
                authorized: session != nil
            )
            banner = "Inquiry sent to E & E Dance Company."
        } catch {
            banner = error.localizedDescription
        }
    }

    private func loadCourses() async {
        if let data = try? await api.getData(path: "/api/v1/courses"),
           let list = try? StudioMapper.courses(from: data) {
            courses = list
        }
    }

    private func loadGalleries() async {
        guard let data = try? await api.getData(path: "/api/v1/galleries"),
              let list = try? StudioMapper.galleries(from: data) else { return }
        var hydrated: [Gallery] = []
        for gallery in list {
            if gallery.thumbnailUrl == nil,
               let detailData = try? await api.getData(path: "/api/v1/galleries/\(gallery.slug)"),
               let detail = try? StudioMapper.gallery(from: detailData) {
                hydrated.append(detail)
            } else {
                hydrated.append(gallery)
            }
        }
        galleries = hydrated
    }

    private func loadEvents() async {
        if let data = try? await api.getData(path: "/api/v1/events", authorized: false),
           let list = try? StudioMapper.events(from: data) {
            events = list
        }
    }

    private func loadBlog() async {
        if let data = try? await api.getData(path: "/api/v1/blog", authorized: false),
           let list = try? StudioMapper.posts(from: data) {
            blogPosts = list
        }
    }

    private func loadPlans() async {
        guard let data = try? await api.getData(
            path: "/rest/v1/site_content",
            query: ["select": "value", "key": "eq.membership"],
            authorized: false
        ), let rows = try? JSONBag.list(from: data),
              let value = rows.first?.key("value") else { return }
        let remote = Dictionary(uniqueKeysWithValues: value.array("plans").compactMap { plan -> (String, JSONBag)? in
            guard let key = plan.string("key") else { return nil }
            return (key, plan)
        })
        membershipPlans = Self.defaultPlans.map { base in
            guard let override = remote[base.key] else { return base }
            let perks = override.array("perks").compactMap(\.string).filter { !$0.isEmpty }
            return MembershipPlan(
                id: base.id,
                key: base.key,
                title: override.string("title")?.nilIfEmpty ?? base.title,
                priceLabel: base.priceLabel,
                priceCents: base.priceCents,
                billingNote: override.string("billing")?.nilIfEmpty ?? base.billingNote,
                perks: perks.isEmpty ? base.perks : perks,
                isRecommended: base.isRecommended
            )
        }
    }

    private func loadUsers() async {
        if let data = try? await api.getData(path: "/api/v1/users"),
           let users = try? StudioMapper.users(from: data) {
            managedUsers = users
        }
    }

    private func refreshProfile() async {
        guard var current = store.session else { return }
        let meData = try? await api.getData(path: "/api/v1/auth/me")
        let parsed = meData.flatMap { try? StudioMapper.user(from: $0) }
        let userID = parsed?.id.nilIfEmpty ?? current.userId.nilIfEmpty ?? AuthLogic.userID(from: current.accessToken) ?? ""
        guard !userID.isEmpty else { return }

        let rolesRaw = await optionalGet(
            path: "/rest/v1/user_roles",
            query: ["select": "role", "user_id": "eq.\(userID)"]
        )
        let memberRaw = await optionalGet(
            path: "/rest/v1/memberships",
            query: [
                "select": "id,plan,status,current_period_end",
                "user_id": "eq.\(userID)",
                "order": "created_at.desc",
                "limit": "1"
            ]
        )
        let profileRaw = await optionalGet(
            path: "/rest/v1/profiles",
            query: [
                "select": "full_name,phone",
                "id": "eq.\(userID)",
                "limit": "1"
            ]
        )
        let courseUnlocksRaw = await optionalGet(
            path: "/rest/v1/course_unlocks",
            query: ["select": "id", "user_id": "eq.\(userID)", "limit": "1"]
        )
        let galleryUnlocksRaw = await optionalGet(
            path: "/rest/v1/gallery_unlocks",
            query: ["select": "id", "user_id": "eq.\(userID)", "limit": "1"]
        )

        let restRoles = rows(from: rolesRaw).compactMap { $0.string("role") }
        let membershipRow = rows(from: memberRaw).first
        let profileRow = rows(from: profileRaw).first
        let paid = !rows(from: courseUnlocksRaw).isEmpty || !rows(from: galleryUnlocksRaw).isEmpty
        let memberActive = Self.membershipActive(membershipRow)
        let hasMembership = memberActive || (parsed?.membership == true)
        let roles = Array(Set(restRoles + (parsed?.roles ?? []))).filter { !$0.isEmpty }
        current.userId = userID
        current.email = parsed?.email.nilIfEmpty ?? current.email
        current.fullName = profileRow?.string("full_name")?.nilIfEmpty ?? parsed?.fullName.nilIfEmpty ?? current.fullName
        current.phone = profileRow?.string("phone") ?? parsed?.phone ?? current.phone
        current.hasMembership = hasMembership
        current.roles = roles
        current.tier = AuthLogic.tier(raw: paid ? "paid" : (parsed?.tierRaw ?? membershipRow?.string("plan")), hasMembership: hasMembership, roles: roles)
        store.save(current)
        session = current
    }

    private func refreshToken() async -> Bool {
        guard let current = store.session, !current.refreshToken.isEmpty else { return false }
        do {
            let data = try await api.sendJSON(
                path: "/api/v1/auth/refresh",
                method: "POST",
                body: RefreshBody(refresh_token: current.refreshToken),
                authorized: false
            )
            let bag = try JSONBag(data: data)
            let access = bag.string("access_token") ?? bag.string("token") ?? bag.key("session")?.string("access_token")
            guard let access, !access.isEmpty else { return false }
            var updated = current
            updated.accessToken = access
            if let refresh = bag.string("refresh_token") ?? bag.key("session")?.string("refresh_token"), !refresh.isEmpty {
                updated.refreshToken = refresh
            }
            store.save(updated)
            session = updated
            return true
        } catch {
            store.clear()
            session = nil
            return false
        }
    }

    private func adoptAuth(_ data: Data, fallbackEmail: String, fallbackName: String) throws {
        let bag = try JSONBag(data: data)
        let access = bag.string("access_token") ?? bag.string("token") ?? bag.key("session")?.string("access_token")
        guard let access, !access.isEmpty else { throw APIError.server(500, "Missing access token in server response") }
        let refresh = bag.string("refresh_token") ?? bag.key("session")?.string("refresh_token") ?? ""
        let parsed = StudioMapper.user(from: bag)
        let userID = parsed.id.nilIfEmpty ?? AuthLogic.userID(from: access) ?? ""
        let auth = AuthSession(
            accessToken: access,
            refreshToken: refresh,
            userId: userID,
            email: parsed.email.nilIfEmpty ?? fallbackEmail,
            fullName: parsed.fullName.nilIfEmpty ?? fallbackName,
            phone: parsed.phone,
            hasMembership: parsed.membership,
            roles: parsed.roles,
            tier: AuthLogic.tier(raw: parsed.tierRaw, hasMembership: parsed.membership, roles: parsed.roles)
        )
        store.save(auth)
        session = auth
    }

    private func optionalGet(
        path: String,
        query: [String: String?] = [:],
        authorized: Bool = true
    ) async -> Data? {
        try? await api.getData(path: path, query: query, authorized: authorized)
    }

    private func rows(from data: Data?) -> [JSONBag] {
        guard let data, !data.isEmpty else { return [] }
        return (try? JSONBag.list(from: data)) ?? []
    }

    private static func membershipActive(_ row: JSONBag?) -> Bool {
        guard let row else { return false }
        let status = row.string("status")?.lowercased() ?? ""
        let end = row.string("current_period_end")
        let notExpired: Bool = {
            guard let end, let date = ISO8601DateFormatter().date(from: end) else { return end == nil }
            return date > Date()
        }()
        return (status == "active" && notExpired) || ((status == "canceled" || status == "cancelled") && end != nil && notExpired)
    }

    static let defaultPlans: [MembershipPlan] = [
        MembershipPlan(
            id: "monthly",
            key: "monthly",
            title: "Monthly Membership",
            priceLabel: "$9.99 / month",
            priceCents: 999,
            billingNote: "Billed every month · cancel anytime",
            perks: [
                "All membership photos & full-length dance videos",
                "Watermark-free 4K original downloads",
                "Member-only online courses & lesson library",
                "Google Drive & Dropbox album downloads"
            ],
            isRecommended: false
        ),
        MembershipPlan(
            id: "yearly",
            key: "yearly",
            title: "Yearly Membership",
            priceLabel: "$99.00 / year",
            priceCents: 9900,
            billingNote: "Billed once a year · save $20.88 vs monthly",
            perks: [
                "Everything in Monthly Membership",
                "Two months free compared to monthly billing",
                "Priority access to studio workshops & recitals",
                "Annual portrait session perk"
            ],
            isRecommended: true
        )
    ]
}

private struct LoginBody: Encodable { let email: String; let password: String }
private struct RegisterBody: Encodable { let email: String; let full_name: String; let password: String }
private struct ProfileBody: Encodable { let full_name: String; let phone: String? }
private struct PasswordBody: Encodable { let current_password: String; let password: String }
private struct UserUpdateBody: Encodable { let roles: [String]; let membership: Bool; let tier: String }
private struct ContactBody: Encodable { let name: String; let email: String; let message: String; let topic: String }
private struct DeleteAccountBody: Encodable {
    let confirm: String
    let password: String
    let current_password: String
}
private struct RefreshBody: Encodable { let refresh_token: String }

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
