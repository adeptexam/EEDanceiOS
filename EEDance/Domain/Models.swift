import Foundation

enum CustomerTier: String, Codable, CaseIterable, Identifiable {
    case free = "FREE"
    case member = "MEMBER"
    case paid = "PAID"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .free: return "Free"
        case .member: return "Member"
        case .paid: return "Paid"
        }
    }

    func canAccess(_ requirement: AccessRequirement, isUnlocked: Bool = false) -> Bool {
        if isUnlocked { return true }
        switch requirement {
        case .free: return true
        case .member: return self == .member || self == .paid
        case .paid: return self == .paid
        }
    }
}

enum AccessRequirement: String, Codable {
    case free = "FREE"
    case member = "MEMBER"
    case paid = "PAID"

    var label: String {
        switch self {
        case .free: return "Free"
        case .member: return "Member"
        case .paid: return "Paid"
        }
    }

    static func fromBackend(_ access: String?, priceCents: Int? = nil) -> AccessRequirement {
        let normalized = access?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        if ["paid", "purchase", "premium"].contains(normalized) { return .paid }
        if ["members", "member"].contains(normalized) { return .member }
        if ["free", "public"].contains(normalized) { return .free }
        if (priceCents ?? 0) > 0 { return .paid }
        return .free
    }
}

struct AuthSession: Codable, Equatable {
    var accessToken: String
    var refreshToken: String
    var userId: String
    var email: String
    var fullName: String
    var phone: String
    var hasMembership: Bool
    var roles: [String]
    var tier: CustomerTier

    var isAdmin: Bool {
        roles.contains { role in
            let value = role.lowercased()
            return value == "admin" || value == "super_admin" || value == "staff"
        }
    }
}

struct Course: Identifiable, Equatable {
    let id: String
    let slug: String
    let title: String
    let summary: String
    let style: String
    let level: String
    let instructorName: String
    let accessRequirement: AccessRequirement
    let priceCents: Int
    let thumbnailUrl: String?
    let isUnlocked: Bool
    var lessons: [Lesson]

    var formattedPrice: String {
        priceCents <= 0 ? "Included" : String(format: "$%.2f", Double(priceCents) / 100.0)
    }
}

struct Lesson: Identifiable, Equatable {
    let id: String
    let courseId: String
    let title: String
    let summary: String
    let moduleTitle: String
    let position: Int
    let durationMinutes: Int
    let isPreview: Bool
    let videoUrl: String?
    let isGated: Bool
}

struct Gallery: Identifiable, Equatable {
    let id: String
    let slug: String
    let title: String
    let description: String
    let kind: String
    let category: String
    let accessRequirement: AccessRequirement
    let priceCents: Int
    let canView: Bool
    let allowDownload: Bool
    let photoCount: Int
    let videoCount: Int
    let thumbnailUrl: String?
    let googleDriveUrl: String?
    let dropboxUrl: String?
    var photos: [GalleryPhoto]
    var videos: [GalleryVideo]
}

struct GalleryVideo: Identifiable, Equatable {
    let id: String
    let title: String
    let durationSeconds: Int
    let accessRequirement: AccessRequirement
    let canViewPlayback: Bool
    let thumbnailUrl: String?
    let videoUrl: String?
    let googleDriveUrl: String?
    let dropboxUrl: String?
}

struct GalleryPhoto: Identifiable, Equatable {
    let id: String
    let altText: String
    let accessRequirement: AccessRequirement
    let canViewOriginal: Bool
    let previewUrl: String?
    let originalUrl: String?
    let googleDriveUrl: String?
    let dropboxUrl: String?
}

struct StudioEvent: Identifiable, Equatable {
    let id: String
    let title: String
    let description: String
    let eventType: String
    let venue: String
    let location: String
    let startsAt: String
    let priceCents: Int
    let capacity: Int

    var formattedPrice: String {
        priceCents <= 0 ? "Free" : String(format: "$%.2f", Double(priceCents) / 100.0)
    }
}

struct BlogPost: Identifiable, Equatable {
    let id: String
    let title: String
    let excerpt: String
    let body: String
    let author: String
    let category: String
    let publishedAt: String
    let coverUrl: String?
}

struct MembershipPlan: Identifiable, Equatable {
    let id: String
    let key: String
    let title: String
    let priceLabel: String
    let priceCents: Int
    let billingNote: String
    let perks: [String]
    let isRecommended: Bool
}

struct ManagedUser: Identifiable, Equatable {
    let id: String
    let email: String
    let fullName: String
    let roles: [String]
    let membership: Bool
    let tier: CustomerTier
}

struct VideoPlaybackItem: Identifiable, Equatable {
    let id = UUID()
    let title: String
    let videoUrl: String
    let summary: String
    let isProtected: Bool
    let googleDriveUrl: String?
    let dropboxUrl: String?
    let allowDownload: Bool
}
