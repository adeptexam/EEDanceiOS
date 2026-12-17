import SwiftUI

struct RootView: View {
    @State private var model = StudioModel()
    @State private var tab = 0

    var body: some View {
        @Bindable var model = model
        NavigationStack {
            VStack(spacing: 0) {
                header
                if model.isLoading {
                    ProgressView()
                        .tint(Color.studioGold)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal)
                }
                Group {
                    switch tab {
                    case 0: CoursesView(model: model)
                    case 1: GalleriesView(model: model)
                    case 2: StudioTabView(model: model)
                    default: AccountView(model: model)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                Divider().overlay(Color.studioBorder)
                tabBar
            }
            .background(Color.studioBackground)
            .navigationBarHidden(true)
        }
        .tint(Color.studioPrimary)
        .task { await model.refreshAll() }
        .sheet(item: $model.selectedCourse) { course in
            CourseDetailView(course: course, model: model)
        }
        .sheet(item: $model.selectedGallery) { _ in
            GalleryDetailView(model: model)
        }
        .fullScreenCover(item: rootVideo) { item in
            VideoPlayerSheet(item: item)
        }
        .sheet(isPresented: $model.showMembershipPlans) {
            MembershipSheet(model: model)
        }
        .alert("E & E Dance", isPresented: Binding(
            get: { model.banner != nil },
            set: { if !$0 { model.banner = nil } }
        )) {
            Button("OK", role: .cancel) { model.banner = nil }
        } message: {
            Text(model.banner ?? "")
        }
    }

    private var rootVideo: Binding<VideoPlaybackItem?> {
        Binding(
            get: {
                guard model.selectedCourse == nil, model.selectedGallery == nil else { return nil }
                return model.activeVideo
            },
            set: { model.activeVideo = $0 }
        )
    }

    private var header: some View {
        HStack(spacing: 12) {
            BrandLogoView(size: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text("E & E Dance")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(Color.studioForeground)
                Text("Company & Photography")
                    .font(.caption2)
                    .foregroundStyle(Color.studioMutedForeground)
            }
            Spacer()
            TierBadge(tier: model.customerTier)
            Button {
                Task { await model.refreshAll() }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .foregroundStyle(Color.studioMutedForeground)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color.studioCard)
        .overlay(alignment: .bottom) { Divider().overlay(Color.studioBorder) }
    }

    private var tabBar: some View {
        HStack {
            tabButton("Courses", "play.circle", 0)
            tabButton("Galleries", "photo.on.rectangle", 1)
            tabButton("Studio", "theatermasks", 2)
            tabButton("Account", "person.circle", 3)
        }
        .padding(.top, 6)
        .padding(.bottom, 8)
        .background(Color.studioCard)
    }

    private func tabButton(_ title: String, _ icon: String, _ index: Int) -> some View {
        Button {
            tab = index
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 20))
                Text(title).font(.caption2.weight(.medium))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .foregroundStyle(tab == index ? Color.studioPrimary : Color.studioMutedForeground)
            .background(tab == index ? Color.studioSecondary : Color.clear)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }
}
