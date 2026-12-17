import SwiftUI

struct GalleriesView: View {
    @Bindable var model: StudioModel

    var body: some View {
        Group {
            if model.galleries.isEmpty && !model.isLoading {
                ContentUnavailableView("No Galleries", systemImage: "photo.on.rectangle", description: Text("Photos and videos will appear here."))
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(model.galleries) { gallery in
                            Button {
                                Task { await model.openGallery(gallery) }
                            } label: {
                                GalleryCard(gallery: gallery)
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

    var body: some View {
        StudioCard {
            RemoteImage(urlString: gallery.thumbnailUrl, height: 160)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(gallery.category.isEmpty ? gallery.kind.capitalized : gallery.category)
                        .font(.caption)
                        .foregroundStyle(Color.studioMutedForeground)
                    Spacer()
                    AccessBadge(requirement: gallery.accessRequirement, unlocked: gallery.canView)
                }
                Text(gallery.title)
                    .font(.headline)
                    .foregroundStyle(Color.studioForeground)
                    .multilineTextAlignment(.leading)
                Text("\(gallery.photoCount) photos · \(gallery.videoCount) videos")
                    .font(.caption)
                    .foregroundStyle(Color.studioMutedForeground)
            }
            .padding(16)
        }
    }
}

struct GalleryDetailView: View {
    let gallery: Gallery
    @Bindable var model: StudioModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var segment = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Media", selection: $segment) {
                    Text("Photos").tag(0)
                    Text("Videos").tag(1)
                }
                .pickerStyle(.segmented)
                .padding()

                if segment == 0 {
                    ScrollView {
                        if gallery.photos.isEmpty {
                            Text(gallery.description.isEmpty ? "No photos in this album yet." : gallery.description)
                                .foregroundStyle(Color.studioMutedForeground)
                                .padding()
                        } else {
                            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                                ForEach(gallery.photos) { photo in
                                    photoCell(photo)
                                }
                            }
                            .padding(.horizontal)
                        }
                    }
                } else {
                    List(gallery.videos) { video in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(video.title)
                                if video.durationSeconds > 0 {
                                    Text(duration(video.durationSeconds))
                                        .font(.caption)
                                        .foregroundStyle(Color.studioMutedForeground)
                                }
                            }
                            Spacer()
                            if video.canViewPlayback && video.videoUrl != nil {
                                Button {
                                    model.playVideo(gallery, video)
                                } label: {
                                    Image(systemName: "play.fill")
                                }
                            } else {
                                Image(systemName: "lock.fill")
                                    .foregroundStyle(Color.studioMutedForeground)
                            }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle(gallery.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !model.customerTier.canAccess(gallery.accessRequirement, isUnlocked: gallery.canView) {
                    GoldButton(title: "Upgrade to Membership") {
                        dismiss()
                        model.showMembershipPlans = true
                    }
                    .padding()
                    .background(.ultraThinMaterial)
                }
            }
        }
    }

    private func photoCell(_ photo: GalleryPhoto) -> some View {
        let url = (photo.canViewOriginal ? photo.originalUrl : nil) ?? photo.previewUrl
        return VStack(alignment: .leading, spacing: 4) {
            RemoteImage(urlString: url, height: 120)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            if photo.canViewOriginal, let drive = photo.googleDriveUrl, let link = URL(string: drive) {
                Button("Drive") { openURL(link) }.font(.caption2)
            }
        }
    }

    private func duration(_ seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }
}
