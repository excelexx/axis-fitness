import Foundation
import SwiftUI

enum AppPhase {
    case loading, setup, locked, ready
}

@MainActor
final class AppModel: ObservableObject {
    @Published var phase: AppPhase = .loading
    @Published var vault: Vault?
    @Published var lastError: String?

    func boot() {
        phase = Vault.exists() ? .locked : .setup
    }

    func createVault(passphrase: String) async {
        do {
            let vault = try Vault.create(passphrase: passphrase)
            self.vault = vault
            phase = .ready
        } catch {
            lastError = error.localizedDescription
        }
    }

    func unlock(passphrase: String) async {
        do {
            let vault = try Vault.unlock(passphrase: passphrase)
            self.vault = vault
            phase = .ready
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }

    func lock() {
        Task { await vault?.lock() }
        vault = nil
        phase = .locked
    }

    func wipe() async {
        await vault?.lock()
        vault = nil
        try? Vault.destroy()
        phase = .setup
    }
}
