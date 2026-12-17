import SwiftUI

struct StudioTabView: View {
    @Bindable var model: StudioModel
    @State private var tab = 0
    @State private var name = ""
    @State private var email = ""
    @State private var topic = "General"
    @State private var message = ""
    @State private var selectedPost: BlogPost?

    var body: some View {
        VStack(spacing: 0) {
            Picker("Studio", selection: $tab) {
                Text("Events").tag(0)
                Text("Journal").tag(1)
                Text("Contact").tag(2)
            }
            .pickerStyle(.segmented)
            .padding()

            if tab == 0 {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        if model.events.isEmpty {
                            Text("No upcoming events.")
                                .foregroundStyle(Color.studioMutedForeground)
                                .padding()
                        }
                        ForEach(model.events) { event in
                            StudioCard {
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(event.eventType.uppercased())
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(Color.studioGold)
                                    Text(event.title).font(.headline)
                                    Text(event.description)
                                        .font(.subheadline)
                                        .foregroundStyle(Color.studioMutedForeground)
                                        .lineLimit(3)
                                    HStack {
                                        Text([event.venue, event.location].filter { !$0.isEmpty }.joined(separator: " · "))
                                        Spacer()
                                        Text(event.formattedPrice).foregroundStyle(Color.studioGold)
                                    }
                                    .font(.caption)
                                    if !event.startsAt.isEmpty {
                                        Text(event.startsAt)
                                            .font(.caption2)
                                            .foregroundStyle(Color.studioMutedForeground)
                                    }
                                }
                                .padding(16)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                }
            } else if tab == 1 {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(model.blogPosts) { post in
                            Button { selectedPost = post } label: {
                                StudioCard {
                                    RemoteImage(urlString: post.coverUrl, height: 140)
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(post.title).font(.headline).foregroundStyle(Color.studioForeground)
                                        Text(post.excerpt)
                                            .font(.subheadline)
                                            .foregroundStyle(Color.studioMutedForeground)
                                            .lineLimit(3)
                                        HStack {
                                            Text(post.author)
                                            Spacer()
                                            Text(post.category)
                                        }
                                        .font(.caption)
                                        .foregroundStyle(Color.studioMutedForeground)
                                    }
                                    .padding(16)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 16)
                }
            } else {
                Form {
                    Section("Contact the studio") {
                        TextField("Name", text: $name)
                        TextField("Email", text: $email)
                            .textInputAutocapitalization(.never)
                            .keyboardType(.emailAddress)
                        Picker("Topic", selection: $topic) {
                            Text("General").tag("General")
                            Text("Classes").tag("Classes")
                            Text("Membership").tag("Membership")
                            Text("Events").tag("Events")
                        }
                        TextField("Message", text: $message, axis: .vertical)
                            .lineLimit(4...8)
                    }
                    Section {
                        GoldButton(title: "Send Message") {
                            let payload = (name, email, topic, message)
                            name = ""; email = ""; message = ""
                            Task { await model.submitContact(name: payload.0, email: payload.1, topic: payload.2, message: payload.3) }
                        }
                    }
                }
            }
        }
        .sheet(item: $selectedPost) { post in
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        RemoteImage(urlString: post.coverUrl, height: 200)
                        Text(post.title).font(.title2.weight(.bold))
                        Text("\(post.author) · \(post.category)")
                            .font(.caption)
                            .foregroundStyle(Color.studioMutedForeground)
                        Text(post.body.isEmpty ? post.excerpt : post.body)
                    }
                    .padding()
                }
                .navigationTitle("Journal")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { selectedPost = nil }
                    }
                }
            }
        }
    }
}
