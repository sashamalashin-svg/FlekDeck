//
//  FlekCertificateImportView.swift
//  LiveContainerSwiftUI
//

import SwiftUI

struct FlekCertificateImportView: View {
    private struct PickedFile {
        let name: String
        let data: Data
    }

    private enum ImportProblem: String {
        case fileUnreadable
        case profileInvalid
        case certUnreadable
        case profileNotDevelopment
        case certNotDevelopment
        case certExpired
        case profileExpired
        case profileMismatch
        case appMismatch

        var title: String { "lc.flek.certImport.error.\(rawValue).title".loc }
        var message: String { "lc.flek.certImport.error.\(rawValue).message".loc }
    }

    @Environment(\.dismiss) private var dismiss

    @State private var profileFile: PickedFile?
    @State private var certificateFile: PickedFile?
    @State private var password = ""
    @State private var profilePickerShown = false
    @State private var certificatePickerShown = false
    @State private var shownProblem: ImportProblem?

    private var canImport: Bool {
        profileFile != nil && certificateFile != nil
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                warning
                filesCard
                importButton
                FlekSetUpWithFlekStoreCard()
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
        .background(Color(UIColor.systemGroupedBackground).ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { ToolbarItem(placement: .principal) { Text("lc.settings.importCertificate".loc).font(.headline) } }
        .betterFileImporter(isPresented: $profilePickerShown, types: [.mobileProvision], callback: { urls in
            if let file = read(urls.first) { profileFile = file }
        }, onDismiss: {
            profilePickerShown = false
        })
        .betterFileImporter(isPresented: $certificatePickerShown, types: [.p12], callback: { urls in
            if let file = read(urls.first) { certificateFile = file }
        }, onDismiss: {
            certificatePickerShown = false
        })
        .alert(Text(shownProblem?.title ?? ""), isPresented: problemShown, presenting: shownProblem) { _ in
            Button("lc.common.ok".loc) {}
                .keyboardShortcut(.defaultAction)
        } message: { problem in
            Text(problem.message)
        }
    }

    private var problemShown: Binding<Bool> {
        Binding(get: { shownProblem != nil }, set: { if !$0 { shownProblem = nil } })
    }

    // MARK: - Sections

    private var warning: some View {
        (Text(Image(systemName: "exclamationmark.triangle.fill"))
            + Text(verbatim: " ")
            + Text(emphasizing: "lc.flek.certImport.warning".loc))
            .font(.system(size: 15))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }

    private var filesCard: some View {
        VStack(spacing: 0) {
            fileRow(systemImage: "doc.badge.gearshape.fill",
                    prompt: "lc.flek.certImport.chooseProfile".loc,
                    file: profileFile,
                    pick: { profilePickerShown = true },
                    clear: { profileFile = nil })
            rowDivider
            fileRow(systemImage: "key.fill",
                    prompt: "lc.flek.certImport.chooseP12".loc,
                    file: certificateFile,
                    pick: { certificatePickerShown = true },
                    clear: { certificateFile = nil })
            rowDivider
            HStack(spacing: 12) {
                rowTile("ellipsis.rectangle.fill")
                SecureField("lc.flek.certImport.password".loc, text: $password)
                    .font(.system(size: 17))
                if !password.isEmpty {
                    clearButton { password = "" }
                }
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 14)
        }
        .background(FlekSetupCardBackground())
    }

    private var importButton: some View {
        Button(action: importCertificate) {
            FlekCapsuleLabel(title: "lc.flek.certImport.import".loc)
        }
        .buttonStyle(FlekCardPressStyle())
        .disabled(!canImport)
        .opacity(canImport ? 1 : 0.5)
    }

    // MARK: - Pieces

    private func fileRow(systemImage: String, prompt: String, file: PickedFile?,
                         pick: @escaping () -> Void, clear: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Button(action: pick) {
                HStack(spacing: 12) {
                    rowTile(systemImage)
                    if let file {
                        Text(file.name)
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } else {
                        Text(prompt)
                            .foregroundStyle(Color.accentColor)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(FlekCardPressStyle())
            if file != nil {
                clearButton(action: clear)
            }
        }
        .font(.system(size: 17))
        .padding(.vertical, 10)
        .padding(.horizontal, 14)
    }

    private func clearButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 17))
                .foregroundStyle(Color(UIColor.tertiaryLabel))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("lc.flek.certImport.clear".loc)
    }

    private func rowTile(_ systemImage: String) -> some View {
        FlekSetupTile(color: .blue, size: 29) {
            Image(systemName: systemImage)
                .font(.system(size: 15))
                .foregroundStyle(.white)
        }
    }

    private var rowDivider: some View {
        Divider().padding(.leading, 14 + 29 + 12)
    }

    // MARK: - Import

    private func read(_ url: URL?) -> PickedFile? {
        guard let url else { return nil }
        do {
            return PickedFile(name: url.lastPathComponent, data: try Data(contentsOf: url))
        } catch {
            shownProblem = .fileUnreadable
            return nil
        }
    }

    private func importCertificate() {
        guard let profileFile, let certificateFile else { return }
        if let problem = problem(profile: profileFile.data, certificate: certificateFile.data) {
            shownProblem = problem
            return
        }
        LCUtils.appGroupUserDefault.set(certificateFile.data, forKey: "LCCertificateData")
        LCUtils.appGroupUserDefault.set(password, forKey: "LCCertificatePassword")
        LCUtils.appGroupUserDefault.set(NSDate.now, forKey: "LCCertificateUpdateDate")
        UserDefaults.standard.set(LCSharedUtils.appGroupID(), forKey: "LCAppGroupID")
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        dismiss()
    }

    private func problem(profile profileData: Data, certificate: Data) -> ImportProblem? {
        guard let profile = LCProvisioningProfile(data: profileData) else {
            return .profileInvalid
        }
        guard let info = LCUtils.getCertInfo(withKeyData: certificate, password: password),
              let certificateTeamID = info["teamId"] as? String else {
            return .certUnreadable
        }
        if let expiry = info["notAfter"] as? Date, expiry < Date() {
            return .certExpired
        }
        if profile.isExpired {
            return .profileExpired
        }
        if certificateTeamID != profile.teamID {
            return .profileMismatch
        }
        if let appTeamID = Self.installedTeamID, appTeamID != certificateTeamID {
            return .appMismatch
        }
        return nil
    }

    private static var installedTeamID: String? {
        let task = SecTaskCreateFromSelf(nil)
        guard let value = SecTaskCopyValueForEntitlement(task, "com.apple.developer.team-identifier" as CFString, nil) else {
            return nil
        }
        return value.takeRetainedValue() as? String
    }
}

struct FlekSetUpWithFlekStoreCard: View {
    private static let flekStoreURL = URL(string: "https://flekstore.com")!

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 8) {
                Image("FlekIconFlekStore")
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(RoundedRectangle(cornerRadius: (52 * 0.2237).rounded(), style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text("lc.flek.certImport.flekstore.title".loc)
                        .font(.system(size: 16, weight: .semibold))
                    Text(emphasizing: "lc.flek.certImport.flekstore.desc".loc)
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Button {
                UIApplication.shared.open(Self.flekStoreURL)
            } label: {
                FlekCapsuleLabel(title: "lc.flek.certImport.flekstore.button".loc)
            }
            .buttonStyle(FlekCardPressStyle())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(FlekSetupCardBackground())
    }
}

struct FlekCapsuleLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 17))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: 50)
            .background(Capsule().fill(Color.accentColor))
    }
}

extension Text {
    init(emphasizing string: String) {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        if let attributed = try? AttributedString(markdown: string, options: options) {
            self.init(attributed)
        } else {
            self.init(verbatim: string)
        }
    }
}
