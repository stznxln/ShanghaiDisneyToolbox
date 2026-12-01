import PhotosUI
import SwiftUI

// MARK: - Check-in collection tab

struct CollectionView: View {
    @EnvironmentObject private var collectionStore: CollectionStore
    @EnvironmentObject private var tripStore: TripStore
    @ObservedObject private var themeManager = ThemeManager.shared
    @State private var selectedAttraction: Attraction?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("已打卡 \(collectionStore.collectedCount(for: tripStore.currentTripId))/\(collectionStore.totalCount)")
                                .font(.parkHeadline)
                            Spacer()
                            Text("\(Int(collectionStore.progress(for: tripStore.currentTripId) * 100))%")
                                .font(.parkHeadline)
                                .foregroundStyle(.secondary)
                        }
                        // One star per attraction: gold when collected.
                        HStack(spacing: 3) {
                            ForEach(0..<collectionStore.totalCount, id: \.self) { index in
                                let collected = index < collectionStore.collectedCount(for: tripStore.currentTripId)
                                Image(systemName: collected ? "star.fill" : "star")
                                    .font(.system(size: 11))
                                    .foregroundStyle(collected ? ParkTheme.gold : ParkTheme.ink.opacity(0.25))
                            }
                        }
                    }
                    .padding()
                    .liquidGlassCard()
                }
                .parkClearRowBackground()

                ForEach(AttractionData.lands, id: \.self) { land in
                    Section {
                        ForEach(AttractionData.attractions(in: land)) { attraction in
                            Button {
                                selectedAttraction = attraction
                            } label: {
                                HStack(spacing: 12) {
                                    checkinThumbnail(for: attraction)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(attraction.name)
                                            .font(.body)
                                            .foregroundStyle(.primary)
                                        Text(attraction.type)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if collectionStore.isCollected(attraction.name, for: tripStore.currentTripId) {
                                        Label("已打卡", systemImage: "checkmark.seal.fill")
                                            .font(.caption)
                                            .foregroundStyle(.green)
                                    } else {
                                        Text("未打卡")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .listRowBackground(
                                collectionStore.isCollected(attraction.name, for: tripStore.currentTripId)
                                    ? ParkTheme.landTint(for: land).opacity(0.55)
                                    : ParkTheme.cardBackground
                            )
                        }
                    } header: {
                        ParkLandHeader(land: land)
                    }
                }
            }
            .parkTab()
            .navigationTitle("打卡收集")
            .sheet(item: $selectedAttraction) { attraction in
                CheckinDetailView(attraction: attraction)
            }
        }
    }

    @ViewBuilder
    private func checkinThumbnail(for attraction: Attraction) -> some View {
        if let checkin = collectionStore.checkin(for: attraction.name, tripId: tripStore.currentTripId),
           let filename = checkin.photoFilename,
           let image = ImageStore.load(folder: "CheckinPhotos", filename: filename) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(ParkTheme.landTint(for: attraction.land))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: "photo")
                        .foregroundStyle(ParkTheme.landColor(for: attraction.land))
                }
        }
    }
}

// MARK: - Check-in detail sheet

struct CheckinDetailView: View {
    @EnvironmentObject private var collectionStore: CollectionStore
    @EnvironmentObject private var tripStore: TripStore
    @Environment(\.dismiss) private var dismiss

    let attraction: Attraction

    @State private var date: Date = Date()
    @State private var note: String = ""
    @State private var currentPhotoFilename: String?
    @State private var pendingImage: UIImage?
    @State private var photoRemoved = false
    @State private var photoItem: PhotosPickerItem?
    @State private var pickedImage: UIImage?
    @State private var showingCamera = false

    private var isCollected: Bool {
        collectionStore.isCollected(attraction.name, for: tripStore.currentTripId)
    }

    /// Image to display: a freshly picked/taken photo wins, otherwise the saved one.
    private var displayImage: UIImage? {
        if let pendingImage { return pendingImage }
        if let pickedImage { return pickedImage }
        guard !photoRemoved,
              let filename = currentPhotoFilename else { return nil }
        return ImageStore.load(folder: "CheckinPhotos", filename: filename)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(attraction.land)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text(attraction.name)
                            .font(.title2)
                            .bold()
                        Text("\(attraction.type) · \(attraction.heightRequirement) · \(attraction.thrill) · 约\(attraction.durationMinutes)分钟")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 4)
                }

                Section("打卡时间") {
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                }

                Section("备注") {
                    TextField("一句话感想（可选）", text: $note, axis: .vertical)
                }

                Section("照片") {
                    if let image = displayImage {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        Button("删除照片", role: .destructive) {
                            pendingImage = nil
                            pickedImage = nil
                            photoRemoved = true
                        }
                    } else {
                        Text("还没有照片")
                            .foregroundStyle(.secondary)
                    }
                    PhotosPicker(selection: $photoItem, matching: .images) {
                        Label("从相册选择", systemImage: "photo.on.rectangle")
                    }
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showingCamera = true
                        } label: {
                            Label("拍照", systemImage: "camera")
                        }
                    }
                }

                Section {
                    Button(isCollected ? "更新打卡" : "打卡") {
                        saveCheckin()
                    }
                    .buttonStyle(ParkButtonStyle())
                    .frame(maxWidth: .infinity)
                    if isCollected {
                        Button("取消打卡", role: .destructive) {
                            collectionStore.removeCheckin(attraction.name, for: tripStore.currentTripId)
                            dismiss()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .navigationTitle("打卡")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                if let existing = collectionStore.checkin(for: attraction.name, tripId: tripStore.currentTripId) {
                    date = existing.date
                    note = existing.note
                    currentPhotoFilename = existing.photoFilename
                }
            }
            .onChange(of: photoItem) { _, newItem in
                Task {
                    guard let newItem,
                          let data = try? await newItem.loadTransferable(type: Data.self),
                          let image = UIImage(data: data) else { return }
                    pickedImage = image
                    photoRemoved = false
                }
            }
            .onChange(of: pickedImage) { _, newImage in
                // Keep the camera result in the same slot as a library pick.
                if newImage != nil { pendingImage = newImage }
            }
            .sheet(isPresented: $showingCamera) {
                CameraPicker(selectedImage: $pickedImage)
            }
        }
    }

    private func saveCheckin() {
        let isNew = !isCollected
        var filename = currentPhotoFilename
        if photoRemoved, let old = filename {
            ImageStore.delete(folder: "CheckinPhotos", filename: old)
            filename = nil
        }
        if let image = pendingImage ?? pickedImage {
            if let old = filename {
                ImageStore.delete(folder: "CheckinPhotos", filename: old)
            }
            filename = ImageStore.save(image, folder: "CheckinPhotos")
        }
        collectionStore.checkin(attraction: attraction, date: date, note: note, photoFilename: filename)
        if isNew {
            NotificationCenter.default.post(name: .parkCelebration, object: nil)
        }
        dismiss()
    }
}
