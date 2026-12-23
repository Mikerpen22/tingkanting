import SwiftUI

struct PassphraseEditor: View {
    @Environment(FamilyStore.self) private var family
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isPrivateCovered) private var isCovered
    @State private var phrase = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("像是「阿嬤的拿手菜」", text: $phrase, prompt: Text("像是「阿嬤的拿手菜」").foregroundStyle(Color(.quiet)))
                        .autocorrectionDisabled()
                        .opacity(isCovered ? 0 : 1)
                        .listRowBackground(Color(.soft))
                } footer: {
                    Text("有人自稱親友要借錢，就問他密語。AI 能學聲音，學不會密語。\n\n當面約好，不要用 LINE 傳。").font(.title3).foregroundStyle(Color(.quiet))
                }
            }
            .font(.title3)
            .scrollContentBackground(.hidden)
            .paper()
            .navigationTitle("通關密語")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消", systemImage: "xmark") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("儲存", systemImage: "checkmark") {
                        family.passphrase = phrase.trimmingCharacters(in: .whitespaces)
                        dismiss()
                    }
                }
            }
            .onAppear { phrase = family.passphrase }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(Color(.paper))
    }
}
