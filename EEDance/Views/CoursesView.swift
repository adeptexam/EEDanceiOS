import SwiftUI

struct CoursesView: View {
    @Bindable var model: StudioModel

    var body: some View {
        Group {
            if model.courses.isEmpty && !model.isLoading {
                ContentUnavailableView("No Courses", systemImage: "play.circle", description: Text("Check back soon for new classes."))
            } else {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(model.courses) { course in
                            Button {
                                Task { await model.openCourse(course) }
                            } label: {
                                CourseCard(course: course, tier: model.customerTier)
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

struct CourseCard: View {
    let course: Course
    let tier: CustomerTier

    private var unlocked: Bool {
        tier.canAccess(course.accessRequirement, isUnlocked: course.accessRequirement == .paid && course.isUnlocked)
    }

    var body: some View {
        StudioCard {
            RemoteImage(urlString: course.thumbnailUrl)
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("\(course.style) · \(course.level)")
                        .font(.caption)
                        .foregroundStyle(Color.studioMutedForeground)
                    Spacer()
                    AccessBadge(requirement: course.accessRequirement, unlocked: unlocked)
                }
                Text(course.title)
                    .font(.headline)
                    .foregroundStyle(Color.studioForeground)
                    .multilineTextAlignment(.leading)
                Text(course.summary)
                    .font(.subheadline)
                    .foregroundStyle(Color.studioMutedForeground)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                HStack {
                    Text(course.instructorName).font(.caption)
                    Spacer()
                    Text(course.formattedPrice)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(Color.studioGold)
                }
                .foregroundStyle(Color.studioMutedForeground)
            }
            .padding(16)
        }
    }
}

struct CourseDetailView: View {
    let course: Course
    @Bindable var model: StudioModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(course.title).font(.title2.weight(.bold))
                        Text(course.summary)
                        HStack {
                            Text(course.instructorName)
                            Spacer()
                            Text(course.formattedPrice).foregroundStyle(Color.studioGold)
                        }
                        .font(.subheadline)
                    }
                    .padding(.vertical, 4)
                }
                Section("Lessons") {
                    if course.lessons.isEmpty {
                        Text("Lessons appear after the course loads.")
                            .foregroundStyle(Color.studioMutedForeground)
                    }
                    ForEach(course.lessons) { lesson in
                        LessonRow(course: course, lesson: lesson, model: model)
                    }
                }
                if !model.customerTier.canAccess(course.accessRequirement, isUnlocked: course.isUnlocked) {
                    Section {
                        Text("This course requires \(course.accessRequirement.label.lowercased()) access on the signed-in account.")
                            .font(.subheadline)
                            .foregroundStyle(Color.studioMutedForeground)
                    }
                }
            }
            .navigationTitle("Course")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .fullScreenCover(item: $model.activeVideo) { item in
                VideoPlayerSheet(item: item)
            }
        }
    }
}

private struct LessonRow: View {
    let course: Course
    let lesson: Lesson
    @Bindable var model: StudioModel

    private var canPlay: Bool {
        lesson.isPreview || model.customerTier.canAccess(course.accessRequirement, isUnlocked: course.isUnlocked)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(lesson.title).font(.body.weight(.medium))
                Text("\(lesson.durationMinutes) min · \(lesson.moduleTitle.isEmpty ? "Lesson" : lesson.moduleTitle)")
                    .font(.caption)
                    .foregroundStyle(Color.studioMutedForeground)
            }
            Spacer()
            if canPlay {
                Button {
                    Task { await model.playLesson(course, lesson) }
                } label: {
                    Image(systemName: "play.circle.fill")
                        .font(.title2)
                        .foregroundStyle(Color.studioPrimary)
                }
                .buttonStyle(.plain)
            } else {
                Image(systemName: "lock.fill")
                    .foregroundStyle(Color.studioMutedForeground)
            }
        }
        .padding(.vertical, 4)
    }
}
