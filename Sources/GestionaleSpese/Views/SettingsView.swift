import SwiftUI

struct SettingsView: View {
    @Environment(DataStore.self) private var store
    @FocusState private var nameFocused: Bool

    private var userName: Binding<String> {
        Binding(
            get: { store.data.settings.userName },
            set: { newValue in
                let value = String(newValue.prefix(Greeting.maxNameLength))
                guard value != store.data.settings.userName else { return }
                store.data.settings.userName = value
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                PageHeader(title: "Impostazioni", subtitle: "Personalizza l'app") { EmptyView() }
                profileCard
                appearanceCard
                accountsCard
            }
            .padding(28)
        }
    }

    private var profileCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                CardHeader(title: "Profilo", subtitle: "Il nome con cui la dashboard ti saluta", icon: "person.crop.circle.fill")
                TextField("Il tuo nome", text: userName, prompt: Text("Es. Marco"))
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.large)
                    .frame(maxWidth: 320)
                    .focused($nameFocused)
                    .onSubmit { nameFocused = false }
                HStack(spacing: 12) {
                    IconBadge(icon: "hand.wave.fill", color: Theme.net, size: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Anteprima")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(Greeting.text(name: store.data.settings.userName))
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .lineLimit(1)
                    }
                }
                Text("Il saluto cambia in base all'orario. Il nome si salva da solo; lascia il campo vuoto per un saluto senza nome.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var appearanceCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                CardHeader(title: "Aspetto", subtitle: "Automatico segue le impostazioni del Mac", icon: "circle.lefthalf.filled")
                Picker("Aspetto", selection: Binding(
                    get: { store.data.settings.appearance },
                    set: { store.data.settings.appearance = $0 }
                )) {
                    ForEach(AppAppearance.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 320, alignment: .leading)
            }
        }
    }

    private var accountsCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                CardHeader(title: "Più persone", icon: "person.2.fill")
                Text("Ogni account utente del Mac ha i propri dati, separati dagli altri. Per far usare l'app a un'altra persona, installala nel suo account o sul suo Mac: partirà da zero, con il suo nome.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
