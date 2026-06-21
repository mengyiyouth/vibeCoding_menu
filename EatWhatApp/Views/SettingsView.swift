import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    @State private var projectURL = ""
    @State private var anonKey = ""
    @State private var householdID = ""
    @State private var householdToken = ""
    @State private var isTokenVisible = false
    @State private var copiedMessage = ""
    @State private var sharingConfig: SharePayload?

    var body: some View {
        Form {
            Section("App") {
                LabeledContent("名字", value: "QQ menu")
                LabeledContent("版本", value: "0.1")
                LabeledContent("模式", value: "本地优先 + Supabase")
            }

            Section("Supabase") {
                TextField("Project URL", text: $projectURL)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)

                SecureField("Anon Key", text: $anonKey)
                    .textInputAutocapitalization(.never)

                TextField("家庭 ID", text: $householdID)
                    .textInputAutocapitalization(.never)

                if isTokenVisible {
                    TextField("家庭同步 Token", text: $householdToken)
                        .textInputAutocapitalization(.never)
                } else {
                    SecureField("家庭同步 Token", text: $householdToken)
                        .textInputAutocapitalization(.never)
                }

                Toggle("显示 Token", isOn: $isTokenVisible)

                Button("生成家庭 ID 和 Token") {
                    store.saveSupabaseConfig(currentConfig)
                    store.createSupabaseHouseholdCredentials()
                    loadConfig()
                }

                Button("保存 Supabase 配置") {
                    store.saveSupabaseConfig(currentConfig)
                }

                Button("立即同步") {
                    store.saveSupabaseConfig(currentConfig)
                    Task {
                        await store.syncWithSupabase()
                    }
                }
                .disabled(!currentConfig.isConfigured)

                Button("复制家庭 ID") {
                    copy(householdID, label: "家庭 ID")
                }
                .disabled(householdID.isEmpty)

                Button("复制 Token") {
                    copy(householdToken, label: "Token")
                }
                .disabled(householdToken.isEmpty)

                Button("分享给老婆") {
                    sharingConfig = SharePayload(text: shareText)
                }
                .disabled(!currentConfig.isConfigured)

                Text(store.syncMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                if !copiedMessage.isEmpty {
                    Text(copiedMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("说明") {
                Text("先在 Supabase SQL Editor 执行 docs/supabase-schema.sql，再把 Project URL 和 anon key 填到这里。两台手机使用同一组家庭 ID 和 Token，就会同步同一份菜品和菜单。保存菜品或菜单后会自动推送；App 打开期间会自动同步，并每隔一小段时间检查另一台手机的新修改。")
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("设置")
        .onAppear {
            loadConfig()
        }
        .sheet(item: $sharingConfig) { payload in
            ShareSheet(items: [payload.text])
        }
    }

    private var currentConfig: SupabaseConfig {
        SupabaseConfig(
            projectURL: projectURL.trimmingCharacters(in: .whitespacesAndNewlines),
            anonKey: anonKey.trimmingCharacters(in: .whitespacesAndNewlines),
            householdID: householdID.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            householdToken: householdToken.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    private func loadConfig() {
        let config = store.supabaseConfig
        projectURL = config.projectURL
        anonKey = config.anonKey
        householdID = config.householdID
        householdToken = config.householdToken
    }

    private var shareText: String {
        """
        QQ menu 家庭同步配置

        Project URL:
        \(projectURL)

        Anon Key:
        \(anonKey)

        家庭 ID:
        \(householdID)

        家庭同步 Token:
        \(householdToken)
        """
    }

    private func copy(_ value: String, label: String) {
        UIPasteboard.general.string = value
        copiedMessage = "\(label) 已复制"
    }
}

private struct SharePayload: Identifiable {
    let id = UUID()
    let text: String
}

private struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
