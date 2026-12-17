import SwiftUI

struct GalleriesView: View {
    @Bindable var model: StudioModel
    @State private var section = 0

    private var photoGalleries: [Gallery] {
        model.galleries.filter {
            $0.kind.caseInsensitiveCompare("photo") == .orderedSame
                || $0.kind.caseInsensitiveCompare("combined") == .orderedSame
                || $0.photoCount > 0
        }
    }

    private var videoGalleries: [Gallery] {
        model.galleries.filter {
            $0.kind.caseInsensitiveCompare("video") == .orderedSame
                || $0.kind.caseInsensitiveCompare("combined") == .orderedSame
                || $0.videoCount > 0
        }
    }

    private var activeGalleries: [Gallery] {
        section == 0 ? photoGalleries : videoGalleries
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Gallery", selection: $section) {
                Text("Photos (\(photoGalleries.count))").tag(0)
                Text("Videos (\(videoGalleries.count))").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            .padding(.top, 12)

            if activeGalleries.isEmpty && !model.isLoading {
                ContentUnavailableView(
                    section == 0 ? "No Photo Galleries" : "No Video Galleries",
                    systemImage: section == 0 ? "photo.on.rectangle" : "play.rectangle",
                    description: Text(section == 0 ? "Photo albums will appear here." : "Performance videos will appear here.")
                )
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(activeGalleries) { gallery in
                            Button {
                                Task { await model.openGallery(gallery, preferVideos: section == 1) }
                            } label: {
                                GalleryCard(gallery: gallery, showsVideos: section == 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(16)
                }
            }
        }
    }
}

struct GalleryCard: View {
    let gallery: Gallery
    var showsVideos: Bool

    var body: some View {
        StudioCard {
            ZStack(alignment: .bottomTrailing) {
                RemoteImage(urlString: cover, height: 180)
                if showsVideos {
                    Color.black.opacity(0.28)
                    Image(systemName: "play.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(.black.opacity(0.65), in: Circle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if let seconds = gallery.videos.first?.durationSeconds, seconds > 0 {
                        Text(Self.duration(seconds))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 4))
                            .padding(8)
                    }
                }
            }
            .frame(height: 180)
            .clipped()

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(showsVideos ? "VIDEOS · \(gallery.videoCount) videos" : "PHOTOS · \(gallery.photoCount) photos")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.studioPrimary)
                    Spacer()
                    AccessBadge(requirement: gallery.accessRequirement, unlocked: gallery.canView)
                }
                Text(gallery.title)
                    .font(.headline)
                    .foregroundStyle(Color.studioForeground)
                    .multilineTextAlignment(.leading)
                if !gallery.description.isEmpty {
                    Text(gallery.description)
                        .font(.caption)
                        .foregroundStyle(Color.studioMutedForeground)
                        .lineLimit(2)
                }
            }
            .padding(16)
        }
    }

    private var cover: String? {
        gallery.thumbnailUrl
            ?? gallery.videos.compactMap(\.thumbnailUrl).first
            ?? gallery.photos.compactMap(\.previewUrl).first
    }

    private static func duration(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}

struct GalleryDetailView: View {
    @Bindable var model: StudioModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var selectedPhoto: GalleryPhoto?

    private var gallery: Gallery? { model.selectedGallery }
    private var isMember: Bool { model.customerTier != .free }

    var body: some View {
        NavigationStack {
            Group {
                if let gallery {
                    if model.galleryPrefersVideos {
                        videoSection(gallery)
                    } else {
                        photoSection(gallery)
                    }
                } else {
                    ProgressView()
                }
            }
            .background(Color.studioBackground)
            .navigationTitle(gallery?.title ?? "Gallery")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if let gallery, !model.customerTier.canAccess(gallery.accessRequirement, isUnlocked: gallery.canView) {
                    Text("This gallery requires \(gallery.accessRequirement.label.lowercased()) access on the signed-in account.")
                        .font(.subheadline)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(Color.studioForeground)
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(.ultraThinMaterial)
                }
            }
            .sheet(item: $selectedPhoto) { photo in
                PhotoViewer(photo: photo, gallery: gallery, isMember: isMember)
            }
            .fullScreenCover(item: $model.activeVideo) { item in
                VideoPlayerSheet(item: item)
            }
        }
    }

    private func photoSection(_ gallery: Gallery) -> some View {
        ScrollView {
            if gallery.photos.isEmpty {
                ContentUnavailableView("No Photos", systemImage: "photo", description: Text(gallery.description.isEmpty ? "This album has no photos yet." : gallery.description))
                    .frame(minHeight: 280)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                    ForEach(gallery.photos) { photo in
                        Button {
                            selectedPhoto = photo
                        } label: {
                            RemoteImage(urlString: photo.previewUrl ?? photo.originalUrl, height: 110)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(16)
            }
        }
    }

    private func videoSection(_ gallery: Gallery) -> some View {
        ScrollView {
            if gallery.videos.isEmpty {
                ContentUnavailableView("No Videos", systemImage: "play.rectangle", description: Text("This gallery has no videos yet."))
                    .frame(minHeight: 280)
            } else {
                LazyVStack(spacing: 12) {
                    ForEach(gallery.videos) { video in
                        videoCard(gallery, video)
                    }
                }
                .padding(16)
            }
        }
    }

    private func videoCard(_ gallery: Gallery, _ video: GalleryVideo) -> some View {
        StudioCard {
            Button {
                Task { await model.playVideo(gallery, video) }
            } label: {
                ZStack {
                    RemoteImage(urlString: video.thumbnailUrl ?? gallery.thumbnailUrl, height: 190)
                    Color.black.opacity(0.22)
                    Image(systemName: "play.fill")
                        .font(.title3)
                        .foregroundStyle(.white)
                        .frame(width: 48, height: 48)
                        .background(.black.opacity(0.65), in: Circle())
                }
                .frame(height: 190)
                .clipped()
            }
            .buttonStyle(.plain)

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(video.title)
                        .font(.headline)
                        .foregroundStyle(Color.studioForeground)
                    Spacer()
                    if video.durationSeconds > 0 {
                        Text(GalleryCard.durationText(video.durationSeconds))
                            .font(.caption)
                            .foregroundStyle(Color.studioMutedForeground)
                    }
                }
                Text("Preview")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.studioPrimary)
                if isMember {
                    memberDownloads(video: video, gallery: gallery)
                }
            }
            .padding(14)
        }
    }

    @ViewBuilder
    private func memberDownloads(video: GalleryVideo, gallery: Gallery) -> some View {
        let drive = video.googleDriveUrl ?? gallery.googleDriveUrl
        let dropbox = video.dropboxUrl ?? gallery.dropboxUrl
        if let drive, let url = URL(string: drive) {
            GoldButton(title: "Download from Google Drive") { openURL(url) }
        } else if let dropbox, let url = URL(string: dropbox) {
            GoldButton(title: "Download from Dropbox") { openURL(url) }
        }
    }
}

private struct PhotoViewer: View {
    let photo: GalleryPhoto
    let gallery: Gallery?
    let isMember: Bool
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    private var displayURL: String? {
        if isMember, photo.canViewOriginal, let original = photo.originalUrl, !original.isEmpty {
            return original
        }
        return photo.previewUrl ?? photo.originalUrl
    }

    private var originalURL: URL? {
        guard isMember, let raw = photo.originalUrl ?? photo.previewUrl, let url = URL(string: raw) else { return nil }
        return url
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    RemoteImage(urlString: displayURL, height: 360)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    Text(isMember && photo.canViewOriginal ? "Full resolution" : "Watermarked preview")
                        .font(.caption)
                        .foregroundStyle(Color.studioMutedForeground)
                    if isMember, let originalURL {
                        GoldButton(title: "Download Original") { openURL(originalURL) }
                    }
                }
                .padding(16)
            }
            .background(Color.studioBackground)
            .navigationTitle(photo.altText.isEmpty ? (gallery?.title ?? "Photo") : photo.altText)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}

extension GalleryCard {
    static func durationText(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
