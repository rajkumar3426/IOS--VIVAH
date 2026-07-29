import SwiftUI
import UniformTypeIdentifiers

/// Full submit UI for an open task. Mirrors Android `TaskBottomSheetContent`.
///
/// The host receives:
///   - `proof`: a local file path (camera/video/audio/doc) **or** the typed text
///     proof when proofType is TEXT.
///   - `input`: the optional textual answer (dropdown choice, time, count, etc.).
///   - The host is responsible for base64-encoding `proof` (when it's a file)
///     and calling `Repository.submitTask`.
struct TaskSubmitSheet: View {
    let taskData: TaskData
    var onSubmit: (_ proof: String, _ input: String?) -> Void

    // Form state
    @State private var textInput: String = ""           // dropdown / answer value
    @State private var proofValue: String? = nil        // file path OR text proof
    @State private var proofText: String = ""           // direct binding for text-proof TextField
    @State private var submitted: Bool = false
    @State private var showDropdown: Bool = false

    // Picker presentation
    @State private var showVideoCamera: Bool = false
    @State private var showDocumentPicker: Bool = false
    @State private var showAudioPicker: Bool = false
    @State private var showTimePicker: Bool = false
    @State private var pickedTime: Date = .init()

   
    @State private var showPhotoSourceDialog: Bool = false
    @State private var showPhotoPicker: Bool = false
    @State private var photoUseCamera: Bool = true

    // Inline voice recorder
    @State private var showAudioRecorder: Bool = false

    // Toast
    @State private var toast: String? = nil

    // MARK: - Derived
    private var lowerTitle: String { taskData.title.lowercased() }
    private var pTypeUp: String { taskData.proofType.uppercased() }
    private var isAudio: Bool   { ["AUDIO", "AUDIOS", "VOICE"].contains(pTypeUp) }
    private var isVideo: Bool   { ["VIDEO", "VIDEOS"].contains(pTypeUp) }
    private var isPhoto: Bool   { ["PHOTO", "PHOTOS"].contains(pTypeUp) }
    private var isDoc: Bool     { ["DOCUMENT", "DOCUMENTS"].contains(pTypeUp) }
    private var isText: Bool    { ["TEXT", "TEXTS"].contains(pTypeUp) }

    private var countLabel: String {
        "(\(taskData.currentProofCount + 1)/\(taskData.requiredProofCount))"
    }

    private var ansType: String { taskData.answerType }
    private var ansLower: String { ansType.lowercased() }
    private var isRichText: Bool { ansLower.contains("rich") || ansLower.contains("text") }
    private var isCount: Bool    { ansLower.contains("count") || ansLower.contains("number") }
    private var isTime: Bool     { ansLower.contains("time") }

    // MARK: - Body

    var body: some View {
        ZStack(alignment: .bottom) {
            ScrollView {
                VStack(spacing: 0) {
                    // Task animation framed in a soft brand-tinted container
                    // for a cleaner presentation than a bare cropped GIF.
                    ZStack {
                        LinearGradient(
                            colors: [
                                Color.primaryBlue.opacity(0.10),
                                Color.darkBlue.opacity(0.06)
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        GIFImage(name: gifAsset(for: lowerTitle))
                            .frame(width: 104, height: 104)
                            .clipShape(RoundedRectangle(cornerRadius: 20))
                    }
                    .frame(width: 132, height: 132)
                    .clipShape(RoundedRectangle(cornerRadius: 28))

                    Spacer().frame(height: 20)

                    Text(taskData.title)
                        .font(.system(size: 22, weight: .heavy))
                        .foregroundColor(.darkBlue)
                        .multilineTextAlignment(.center)

                    Spacer().frame(height: 8)

                    HStack(spacing: 6) {
                        Image(systemName: "star.fill")
                            .resizable().scaledToFit()
                            .frame(width: 14, height: 14)
                            .foregroundColor(.primaryBlue)
                        Text("Reward: +\(taskData.earnedPoints) Points")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(.primaryBlue)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    .background(Capsule().fill(Color.primaryBlue.opacity(0.10)))

                    Spacer().frame(height: 24)

                    if taskData.requiredProofCount > 0 {
                        proofSection
                    }

                    if !taskData.dropdownOptions.isEmpty {
                        Spacer().frame(height: 16)
                        dropdownSection
                    } else if ansType != "None" && ansType != "NONE" && ansType != "DROPDOWN" {
                        Spacer().frame(height: 12)
                        answerInputSection
                    }

                    Spacer().frame(height: 20)
                    submitButton
                    Spacer().frame(height: 16)
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
            }

            if let t = toast {
                Text(t)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Capsule().fill(Color.black.opacity(0.85)))
                    .padding(.bottom, 24)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .fullScreenCover(isPresented: $showPhotoPicker) {
            if photoUseCamera {
                CameraPicker(
                    mediaType: .photo,
                    onCapture: { url in
                        proofValue = url.path
                        showPhotoPicker = false
                    },
                    onCancel: { showPhotoPicker = false }
                )
                .ignoresSafeArea()
            } else {
                DocumentPicker(
                    contentTypes: [.image],
                    onPick: { url in
                        proofValue = url.path
                        showPhotoPicker = false
                    },
                    onCancel: { showPhotoPicker = false }
                )
                .ignoresSafeArea()
            }
        }
        .fullScreenCover(isPresented: $showVideoCamera) {
            CameraPicker(
                mediaType: .video,
                onCapture: { url in
                    proofValue = url.path
                    showVideoCamera = false
                },
                onCancel: { showVideoCamera = false }
            )
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showDocumentPicker) {
            DocumentPicker(
                contentTypes: [.item],
                onPick: { url in
                    proofValue = url.path
                    showDocumentPicker = false
                },
                onCancel: { showDocumentPicker = false }
            )
            .ignoresSafeArea()
        }
        .fullScreenCover(isPresented: $showAudioPicker) {
            DocumentPicker(
                contentTypes: [.audio, .mp3, .mpeg4Audio, .wav],
                onPick: { url in
                    proofValue = url.path
                    showAudioPicker = false
                },
                onCancel: { showAudioPicker = false }
            )
            .ignoresSafeArea()
        }
        .sheet(isPresented: $showTimePicker) {
            timePickerSheet
        }
        .confirmationDialog("Add Photo Proof", isPresented: $showPhotoSourceDialog, titleVisibility: .visible) {
            Button("📸 Open Camera") {
                photoUseCamera = true
                showPhotoPicker = true
            }
            Button("📁 Choose from File") {
                photoUseCamera = false
                showPhotoPicker = true
            }
            Button("Cancel", role: .cancel) {}
        }
    }

    // MARK: - Proof section

    @ViewBuilder
    private var proofSection: some View {
        if isPhoto || isVideo || isAudio || isDoc {
            if proofValue == nil {
                if isPhoto {
                    pickButton("📷 Add Photo \(countLabel)") { showPhotoSourceDialog = true }
                } else if isVideo {
                    pickButton("🎥 Record Video \(countLabel)") { showVideoCamera = true }
                } else if isDoc {
                    pickButton("📄 Select Document \(countLabel)") { showDocumentPicker = true }
                } else if isAudio {
                    // Audio: Record (inline AVAudioRecorder) + Folder (file picker)
                    if showAudioRecorder {
                        AudioRecorderView(
                            onSaved: { url in
                                proofValue = url.path
                                showAudioRecorder = false
                            },
                            onCancel: { showAudioRecorder = false }
                        )
                    } else {
                        HStack(spacing: 12) {
                            pickButton("🎙️ Record") {
                                showAudioRecorder = true
                            }
                            .frame(maxWidth: .infinity)
                            pickButton("🎵 Folder") {
                                showAudioPicker = true
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                }
                Text("Required \(countLabel)")
                    .font(.system(size: 11))
                    .foregroundColor(.gray)
                    .padding(.top, 4)
                    .frame(maxWidth: .infinity)
            } else {
                Button {
                    if !submitted { proofValue = nil }
                } label: {
                    Text("Media Selected ✓ (Tap to clear)")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.successGreen)
                        .frame(maxWidth: .infinity)
                        .padding(16)
                        .background(
                            RoundedRectangle(cornerRadius: 16)
                                .fill(Color.successGreen.opacity(0.15))
                        )
                }
                .disabled(submitted)
            }
        } else if isText {
            TextField("Write your Proof", text: $proofText, axis: .vertical)
                .lineLimit(1...6)
                .textInputAutocapitalization(.sentences)
                .padding(.horizontal, 14).padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .stroke(Color.gray.opacity(0.5), lineWidth: 1)
                )
                .foregroundColor(.darkBlue)
                .onChange(of: proofText) { _, new in
                    proofValue = new.isEmpty ? nil : new
                }
        }
    }

    @ViewBuilder
    private func pickButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.primaryBlue)
                .frame(maxWidth: .infinity)
                .padding(16)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.primaryBlue.opacity(0.10))
                )
        }
        .disabled(submitted)
    }

    // MARK: - Dropdown

    @ViewBuilder
    private var dropdownSection: some View {
        let hasSelection = !textInput.isEmpty

        VStack(alignment: .leading, spacing: 8) {
            Text("Choose an option")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.gray)
                .padding(.leading, 4)

            Button {
                showDropdown = true
            } label: {
                HStack(spacing: 10) {
                    if hasSelection {
                        Image(systemName: "checkmark.circle.fill")
                            .resizable().frame(width: 18, height: 18)
                            .foregroundColor(.primaryBlue)
                    }
                    Text(textInput.isEmpty ? "Select Option" : textInput)
                        .font(.system(size: 15, weight: hasSelection ? .bold : .regular))
                        .foregroundColor(hasSelection ? .darkBlue : .gray)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.down")
                        .foregroundColor(.primaryBlue)
                        .rotationEffect(.degrees(showDropdown ? 180 : 0))
                        .animation(.easeInOut(duration: 0.22), value: showDropdown)
                }
                .padding(.horizontal, 16).padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 14)
                        .fill(hasSelection ? Color.primaryBlue.opacity(0.06) : Color.white)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14)
                        .stroke(
                            hasSelection ? Color.primaryBlue : Color.gray.opacity(0.35),
                            lineWidth: hasSelection ? 1.5 : 1
                        )
                )
                .shadow(color: hasSelection ? Color.primaryBlue.opacity(0.1) : .clear,
                        radius: hasSelection ? 4 : 0)
            }
            .confirmationDialog("Select an option", isPresented: $showDropdown, titleVisibility: .visible) {
                ForEach(taskData.dropdownOptions, id: \.self) { opt in
                    Button(opt) { textInput = opt }
                }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    // MARK: - Answer input (rich/count/time)

    @ViewBuilder
    private var answerInputSection: some View {
        if isTime {
            Button {
                showTimePicker = true
            } label: {
                Text(textInput.isEmpty ? "Select Time" : textInput)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(.darkBlue)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14).padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                    )
            }
        } else {
            VStack(alignment: .trailing, spacing: 4) {
                if isRichText {
                    TextEditor(text: $textInput)
                        .frame(minHeight: 90, maxHeight: 180)
                        .padding(8)
                        .background(
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                        )
                        .foregroundColor(.darkBlue)
                        .onChange(of: textInput) { _, new in
                            if new.count > 250 {
                                textInput = String(new.prefix(250))
                            }
                        }
                } else {
                    TextField(
                        "Enter \(ansType)\(isCount ? " (Numbers only)" : "")",
                        text: $textInput
                    )
                    .keyboardType(isCount ? .numberPad : .default)
                    .padding(.horizontal, 14).padding(.vertical, 14)
                    .background(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(Color.gray.opacity(0.4), lineWidth: 1)
                    )
                    .foregroundColor(.darkBlue)
                    .onChange(of: textInput) { _, new in
                        if isCount {
                            let filtered = new.filter(\.isNumber)
                            if filtered != new { textInput = filtered }
                        } else if new.count > 250 {
                            textInput = String(new.prefix(250))
                        }
                    }
                }

                if !isCount {
                    Text("\(textInput.count)/250")
                        .font(.system(size: 11))
                        .foregroundColor(.gray)
                }
            }
        }
    }

    @ViewBuilder
    private var timePickerSheet: some View {
        NavigationStack {
            VStack {
                DatePicker(
                    "Pick a time",
                    selection: $pickedTime,
                    displayedComponents: [.hourAndMinute]
                )
                .datePickerStyle(.wheel)
                .labelsHidden()
                .padding()
                Spacer()
            }
            .navigationTitle("Select Time")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { showTimePicker = false }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        let f = DateFormatter()
                        f.dateFormat = "hh:mm a"
                        textInput = f.string(from: pickedTime)
                        showTimePicker = false
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }

    // MARK: - Submit

    @ViewBuilder
    private var submitButton: some View {
        Button(action: doSubmit) {
            Text("Submit (\(taskData.currentProofCount + 1)/\(taskData.requiredProofCount))")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.white)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.primaryBlue)
                )
                .shadow(color: Color.primaryBlue.opacity(0.3), radius: 6, y: 3)
        }
        .disabled(submitted)
        .opacity(submitted ? 0.6 : 1)
    }

    private func doSubmit() {
        let pType = pTypeUp
        let needsProof = taskData.requiredProofCount > 0 && pType != "NONE" && !pType.isEmpty
        let proofFilled = !(proofValue ?? "").isEmpty
        let needsInput = ansType != "None" && ansType != "NONE"
        let inputFilled = !textInput.isEmpty

        if needsProof && !proofFilled {
            showToast("Missing Proof: Please upload \(taskData.proofType)")
            return
        }
        if needsInput && !inputFilled {
            showToast("Missing Input: Please enter \(ansType)")
            return
        }

        guard !submitted else { return }
        submitted = true
        let proof = proofValue ?? textInput
        let input = textInput.isEmpty ? nil : textInput
        onSubmit(proof, input)
    }

    // MARK: - Toast

    private func showToast(_ message: String) {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { toast = message }
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_300_000_000)
            withAnimation(.easeOut(duration: 0.25)) { toast = nil }
        }
    }
}
