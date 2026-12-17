import Foundation

enum StudioMapper {
    static func courses(from data: Data) throws -> [Course] {
        try JSONBag.list(from: data, preferredKeys: ["data", "courses"]).map(course)
    }

    static func course(from data: Data) throws -> Course {
        let bag = try JSONBag(data: data)
        if let nested = bag.key("data") ?? bag.key("course") {
            return course(nested)
        }
        return course(bag)
    }

    static func lesson(from data: Data) throws -> Lesson {
        let bag = try JSONBag(data: data)
        return lesson(bag.key("data") ?? bag.key("lesson") ?? bag)
    }

    static func galleries(from data: Data) throws -> [Gallery] {
        try JSONBag.list(from: data, preferredKeys: ["data", "galleries"]).map(gallery)
    }

    static func gallery(from data: Data) throws -> Gallery {
        let bag = try JSONBag(data: data)
        return gallery(bag.key("data") ?? bag.key("gallery") ?? bag)
    }

    static func events(from data: Data) throws -> [StudioEvent] {
        try JSONBag.list(from: data, preferredKeys: ["data", "events"]).map { bag in
            StudioEvent(
                id: bag.string("id") ?? UUID().uuidString,
                title: bag.string("title") ?? "Studio Event",
                description: bag.string("description") ?? "",
                eventType: bag.string("event_type") ?? bag.string("eventType") ?? "",
                venue: bag.string("venue") ?? "",
                location: bag.string("location") ?? "",
                startsAt: bag.string("starts_at") ?? bag.string("startsAt") ?? "",
                priceCents: bag.int("price_cents") ?? bag.int("priceCents") ?? 0,
                capacity: bag.int("capacity") ?? 0
            )
        }
    }

    static func posts(from data: Data) throws -> [BlogPost] {
        try JSONBag.list(from: data, preferredKeys: ["data", "posts"]).map { bag in
            BlogPost(
                id: bag.string("id") ?? UUID().uuidString,
                title: bag.string("title") ?? "Journal",
                excerpt: bag.string("excerpt") ?? "",
                body: bag.string("body") ?? "",
                author: bag.string("author") ?? "E & E Dance",
                category: bag.string("category") ?? "",
                publishedAt: bag.string("published_at") ?? bag.string("publishedAt") ?? "",
                coverUrl: APIClient.shared.resolve(bag.string("cover_url") ?? bag.string("coverUrl"))
            )
        }
    }

    static func users(from data: Data) throws -> [ManagedUser] {
        let rows = try JSONBag.list(from: data, preferredKeys: ["users", "data"])
        return rows.map { user(from: $0).managed }
    }

    static func user(from data: Data) throws -> ParsedUser {
        let bag = try JSONBag(data: data)
        return user(from: bag.key("data") ?? bag.key("user") ?? bag)
    }

    static func checkoutURL(from data: Data) -> String? {
        guard let bag = try? JSONBag(data: data) else { return nil }
        let raw = bag.string("checkout_url") ?? bag.string("payment_url") ?? bag.string("url")
        return APIClient.shared.resolve(raw)
    }

    private static func course(_ bag: JSONBag) -> Course {
        let style = bag.string("style") ?? ""
        let price = bag.int("price_cents") ?? bag.int("priceCents") ?? 0
        let access = AccessRequirement.fromBackend(bag.string("access"), priceCents: price)
        let unlocked = bag.bool("is_unlocked") == true || bag.bool("isUnlocked") == true || bag.bool("can_view") == true || bag.bool("canView") == true
        let thumb = mediaURL(bag, keys: ["thumbnail_url", "thumbnailUrl"], pathKeys: ["thumbnail_path", "thumbnailPath"], bucket: "course-media")
            ?? defaultThumbnail(style)
        return Course(
            id: bag.string("id") ?? UUID().uuidString,
            slug: bag.string("slug")?.nilIfEmpty ?? bag.string("id") ?? "",
            title: bag.string("title") ?? "Course",
            summary: bag.string("summary") ?? "",
            style: style,
            level: bag.string("level") ?? "",
            instructorName: bag.string("instructor_name") ?? bag.string("instructorName") ?? "",
            accessRequirement: access,
            priceCents: price,
            thumbnailUrl: thumb,
            isUnlocked: unlocked,
            lessons: bag.array("lessons").map(lesson).sorted { $0.position < $1.position }
        )
    }

    private static func lesson(_ bag: JSONBag) -> Lesson {
        let video = mediaURL(bag, keys: ["playback_url", "playbackUrl", "video_url", "videoUrl"], pathKeys: ["video_path", "videoPath"], bucket: "course-media")
        let gated = bag.bool("gated") == true || bag.bool("can_view") == false || bag.bool("canView") == false
        return Lesson(
            id: bag.string("id") ?? UUID().uuidString,
            courseId: bag.string("course_id") ?? bag.string("courseId") ?? "",
            title: bag.string("title") ?? "Lesson",
            summary: bag.string("summary") ?? "",
            moduleTitle: bag.string("module_title") ?? bag.string("moduleTitle") ?? "",
            position: bag.int("position") ?? 0,
            durationMinutes: bag.int("duration_minutes") ?? bag.int("durationMinutes") ?? 0,
            isPreview: bag.bool("is_preview") == true || bag.bool("isPreview") == true,
            videoUrl: video,
            isGated: gated
        )
    }

    private static func gallery(_ bag: JSONBag) -> Gallery {
        let price = bag.int("price_cents") ?? 0
        let access = AccessRequirement.fromBackend(bag.string("access"), priceCents: price)
        let links = bag.array("item_links").reduce(into: [String: JSONBag]()) { result, item in
            if let id = item.string("item_id") { result[id] = item }
        }
        let cloud = classify(bag.string("google_link"), bag.string("drive_link"), bag.string("dropbox_link"), bag.string("dropbox_url"))
        let photos = bag.array("photos").sorted { ($0.int("position") ?? 0) < ($1.int("position") ?? 0) }.map { photo($0, galleryAccess: bag.string("access"), price: price, links: links, galleryCloud: cloud) }
        let videos = bag.array("videos").sorted { ($0.int("position") ?? 0) < ($1.int("position") ?? 0) }.map { video($0, titleFallback: bag.string("title") ?? "Studio Video", galleryAccess: bag.string("access"), price: price, links: links, galleryCloud: cloud) }
        let thumb = mediaURL(bag, keys: ["thumbnail_url", "thumbnailUrl"], pathKeys: ["thumbnail_path", "thumbnailPath", "cover_path", "coverPath"], bucket: "gallery-previews")
            ?? videos.compactMap(\.thumbnailUrl).first
            ?? photos.compactMap(\.previewUrl).first
        let slug = bag.string("slug")?.nilIfEmpty ?? bag.string("id") ?? ""
        let title = bag.string("title")?.nilIfEmpty ?? slug.replacingOccurrences(of: "-", with: " ").capitalized
        return Gallery(
            id: bag.string("id") ?? slug,
            slug: slug,
            title: title,
            description: bag.string("description") ?? "",
            kind: bag.string("kind") ?? "photo",
            category: bag.string("category") ?? "",
            accessRequirement: access,
            priceCents: price,
            canView: bag.bool("can_view") ?? bag.bool("canView") ?? true,
            allowDownload: bag.bool("allow_download") == true || bag.bool("allowDownload") == true,
            photoCount: bag.int("photo_count") ?? bag.int("photoCount") ?? photos.count,
            videoCount: bag.int("video_count") ?? bag.int("videoCount") ?? videos.count,
            thumbnailUrl: thumb,
            googleDriveUrl: cloud.drive,
            dropboxUrl: cloud.dropbox,
            photos: photos,
            videos: videos
        )
    }

    private static func photo(_ bag: JSONBag, galleryAccess: String?, price: Int, links: [String: JSONBag], galleryCloud: CloudLinks) -> GalleryPhoto {
        let item = bag.string("id").flatMap { links[$0] }
        let cloud = classify(
            bag.string("google_link"), bag.string("drive_link"), bag.string("dropbox_link"), bag.string("dropbox_url"),
            item?.string("google_link"), item?.string("drive_link"), item?.string("drive_url"), item?.string("dropbox_link"), item?.string("dropbox_url")
        )
        return GalleryPhoto(
            id: bag.string("id") ?? UUID().uuidString,
            altText: bag.string("alt_text") ?? bag.string("altText") ?? "",
            accessRequirement: AccessRequirement.fromBackend(bag.string("effective_access") ?? galleryAccess, priceCents: price),
            canViewOriginal: bag.bool("can_view_original") == true || bag.bool("canViewOriginal") == true,
            previewUrl: mediaURL(bag, keys: ["preview_url", "previewUrl"], pathKeys: ["preview_path", "previewPath"], bucket: "gallery-previews"),
            originalUrl: mediaURL(bag, keys: ["original_url", "originalUrl"], pathKeys: ["original_path", "originalPath"], bucket: "gallery-originals"),
            googleDriveUrl: cloud.drive ?? galleryCloud.drive,
            dropboxUrl: cloud.dropbox ?? galleryCloud.dropbox
        )
    }

    private static func video(_ bag: JSONBag, titleFallback: String, galleryAccess: String?, price: Int, links: [String: JSONBag], galleryCloud: CloudLinks) -> GalleryVideo {
        let item = bag.string("id").flatMap { links[$0] }
        let cloud = classify(
            bag.string("google_link"), bag.string("drive_link"), bag.string("dropbox_link"), bag.string("dropbox_url"),
            item?.string("google_link"), item?.string("drive_link"), item?.string("drive_url"), item?.string("dropbox_link"), item?.string("dropbox_url")
        )
        return GalleryVideo(
            id: bag.string("id") ?? UUID().uuidString,
            title: bag.string("title")?.nilIfEmpty ?? titleFallback,
            durationSeconds: bag.int("duration_seconds") ?? bag.int("durationSeconds") ?? 0,
            accessRequirement: AccessRequirement.fromBackend(bag.string("effective_access") ?? galleryAccess, priceCents: price),
            canViewPlayback: bag.bool("can_view_playback") ?? bag.bool("canViewPlayback") ?? true,
            thumbnailUrl: mediaURL(bag, keys: ["thumbnail_url", "thumbnailUrl"], pathKeys: ["thumbnail_path", "thumbnailPath"], bucket: "gallery-previews"),
            videoUrl: mediaURL(bag, keys: ["playback_url", "playbackUrl", "video_url", "videoUrl"], pathKeys: ["video_path", "videoPath"], bucket: "gallery-videos"),
            googleDriveUrl: cloud.drive ?? galleryCloud.drive,
            dropboxUrl: cloud.dropbox ?? galleryCloud.dropbox
        )
    }

    struct ParsedUser {
        var id: String
        var email: String
        var fullName: String
        var phone: String
        var membership: Bool
        var roles: [String]
        var tierRaw: String?

        var managed: ManagedUser {
            ManagedUser(
                id: id,
                email: email,
                fullName: fullName,
                roles: roles,
                membership: membership,
                tier: AuthLogic.tier(raw: tierRaw, hasMembership: membership, roles: roles)
            )
        }
    }

    static func user(from bag: JSONBag) -> ParsedUser {
        let user = bag.key("user") ?? bag.key("data") ?? bag
        let metadata = user.key("user_metadata")
        let appMeta = user.key("app_metadata")
        var roles = stringList(bag.key("roles"))
        if roles.isEmpty { roles = stringList(user.key("roles")) }
        if roles.isEmpty { roles = stringList(appMeta?.key("roles")) }
        if let single = bag.string("role") ?? user.string("role") ?? appMeta?.string("role"), !roles.contains(single) {
            roles.append(single)
        }
        let membership = bag.bool("membership") == true || user.bool("membership") == true
            || bag.bool("is_member") == true || user.bool("is_member") == true
            || bag.bool("has_membership") == true || user.bool("has_membership") == true
        let paid = bag.bool("is_paid") == true || user.bool("is_paid") == true || bag.bool("paid") == true
        let rawTier = bag.string("tier") ?? user.string("tier") ?? bag.string("plan") ?? user.string("plan") ?? bag.string("membership_status")
        return ParsedUser(
            id: user.string("id") ?? bag.string("id") ?? "",
            email: user.string("email") ?? bag.string("email") ?? "",
            fullName: user.string("full_name") ?? metadata?.string("full_name") ?? user.string("name") ?? metadata?.string("name") ?? "",
            phone: user.string("phone") ?? metadata?.string("phone") ?? "",
            membership: membership,
            roles: roles,
            tierRaw: paid ? "paid" : rawTier
        )
    }

    private static func stringList(_ bag: JSONBag?) -> [String] {
        guard let bag else { return [] }
        return (bag.array ?? []).compactMap { JSONBag($0).string }.filter { !$0.isEmpty }
    }

    private static func mediaURL(_ bag: JSONBag, keys: [String], pathKeys: [String], bucket: String) -> String? {
        for key in keys {
            if let value = bag.string(key) { return resolveMedia(value, bucket: bucket) }
        }
        let wantsThumbnail = keys.contains { $0.localizedCaseInsensitiveContains("thumbnail") || $0.localizedCaseInsensitiveContains("preview") || $0.localizedCaseInsensitiveContains("cover") }
        if wantsThumbnail, let thumb = bag.key("thumbnail") {
            if let url = thumb.string("url") ?? thumb.string("path") {
                return resolveMedia(url, bucket: bucket)
            }
        }
        for nested in ["playback", "video", "media", "file"] {
            guard let child = bag.key(nested) else { continue }
            if let url = child.string("url") ?? child.string("playback_url") ?? child.string("src") ?? child.string("path") {
                return resolveMedia(url, bucket: bucket)
            }
        }
        for key in pathKeys {
            if let path = bag.string(key) { return resolveMedia(path, bucket: bucket) }
        }
        return nil
    }

    private static func resolveMedia(_ raw: String, bucket: String) -> String? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.lowercased() != "null" else { return nil }
        if value.hasPrefix("http://") || value.hasPrefix("https://") { return value }
        if value.hasPrefix("/api/") || value.hasPrefix("/storage/") {
            return APIClient.shared.resolve(value)
        }
        if value.hasPrefix("api/") || value.hasPrefix("storage/") {
            return APIClient.shared.resolve("/" + value)
        }
        var path = value.hasPrefix("/") ? String(value.dropFirst()) : value
        if path.hasPrefix("\(bucket)/") {
            path = String(path.dropFirst(bucket.count + 1))
        }
        let encoded = path.split(separator: "/").map { segment -> String in
            let text = String(segment)
            if text.contains("%") { return text }
            return text.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? text
        }.joined(separator: "/")
        return APIClient.shared.resolve("/api/v1/storage/\(bucket)/\(encoded)")
    }

    private struct CloudLinks {
        var drive: String?
        var dropbox: String?
    }

    private static func classify(_ values: String?...) -> CloudLinks {
        var links = CloudLinks()
        for value in values {
            guard let url = value?.trimmingCharacters(in: .whitespacesAndNewlines),
                  url.hasPrefix("http://") || url.hasPrefix("https://") else { continue }
            let lower = url.lowercased()
            if links.dropbox == nil, lower.contains("dropbox.com") || lower.contains("dropboxusercontent.com") {
                links.dropbox = url
            } else if links.drive == nil, lower.contains("drive.google.com") || lower.contains("docs.google.com") {
                links.drive = url
            }
        }
        return links
    }

    static func defaultThumbnail(_ style: String) -> String {
        switch style.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
        case "ballet", "lyrical":
            return "https://api.eedanceco.com/storage/v1/object/public/site-media/slides/d9e14327-62f0-4c7d-8709-be899f708018.jpg"
        case "hip hop", "kids creative":
            return "https://api.eedanceco.com/storage/v1/object/public/site-media/slides/89c8b55b-6796-4f5b-936c-92fabb50c562.jpg"
        default:
            return "https://api.eedanceco.com/storage/v1/object/public/site-media/slides/be7d6538-be0c-4abe-80ba-7df2112cab2c.jpg"
        }
    }
}

enum AuthLogic {
    static func tier(raw: String?, hasMembership: Bool, roles: [String]) -> CustomerTier {
        let normalized = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        let roleSet = Set(roles.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        if ["paid", "premium", "pro", "vip"].contains(normalized) || roleSet.contains("paid") {
            return .paid
        }
        if hasMembership
            || ["member", "members", "active", "monthly", "yearly"].contains(normalized)
            || !roleSet.isDisjoint(with: ["member", "instructor", "admin", "super_admin"]) {
            return .member
        }
        return .free
    }

    static func userID(from jwt: String) -> String? {
        let parts = jwt.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var payload = String(parts[1])
        payload = payload.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        let padding = (4 - payload.count % 4) % 4
        payload += String(repeating: "=", count: padding)
        guard let data = Data(base64Encoded: payload),
              let bag = try? JSONBag(data: data) else { return nil }
        return bag.string("sub")
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
