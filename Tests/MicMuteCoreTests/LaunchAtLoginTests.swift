import Testing
@testable import MicMuteCore

@MainActor
private final class FakeLoginItemService: LoginItemControlling {
    struct Failure: Error {}

    var status: LoginItemStatus
    var statusAfterRegister: LoginItemStatus = .enabled
    var failNext = false
    private(set) var calls: [String] = []

    init(status: LoginItemStatus) {
        self.status = status
    }

    func register() throws {
        calls.append("register")
        if failNext { throw Failure() }
        status = statusAfterRegister
    }

    func unregister() throws {
        calls.append("unregister")
        if failNext { throw Failure() }
        status = .notRegistered
    }
}

@MainActor
struct LaunchAtLoginTests {
    @Test func offByDefaultAndNothingRegisteredUntilChosen() {
        let service = FakeLoginItemService(status: .notRegistered)
        let item = LaunchAtLogin(service: service)

        #expect(item.presentation() == .init(status: .notRegistered))
        #expect(!item.presentation().isChecked)
        #expect(item.presentation().title == "Open at Login")
        #expect(service.calls.isEmpty)
    }

    @Test func choosingTogglesOnThenOff() throws {
        let service = FakeLoginItemService(status: .notRegistered)
        let item = LaunchAtLogin(service: service)

        #expect(try item.toggle() == false)
        #expect(item.presentation().isChecked)
        #expect(try item.toggle() == false)
        #expect(!item.presentation().isChecked)
        #expect(service.calls == ["register", "unregister"])
    }

    @Test func checkmarkFollowsChangesMadeInSystemSettings() {
        let service = FakeLoginItemService(status: .notRegistered)
        let item = LaunchAtLogin(service: service)

        service.status = .enabled
        #expect(item.presentation().isChecked)
        service.status = .notRegistered
        #expect(!item.presentation().isChecked)
    }

    @Test func approvalNeededPointsToLoginItemsSettings() throws {
        let service = FakeLoginItemService(status: .requiresApproval)
        let item = LaunchAtLogin(service: service)

        #expect(!item.presentation().isChecked)
        #expect(item.presentation().title == "Open at Login (approve in Login Items)")
        #expect(try item.toggle() == true)
        #expect(service.calls.isEmpty)
    }

    @Test func registeringThatNeedsApprovalAsksToOpenSettings() throws {
        let service = FakeLoginItemService(status: .notRegistered)
        service.statusAfterRegister = .requiresApproval
        let item = LaunchAtLogin(service: service)

        #expect(try item.toggle() == true)
        #expect(!item.presentation().isChecked)
    }

    @Test func failureNamesWhatFailedAndLeavesCheckmarkOnRealState() {
        let service = FakeLoginItemService(status: .notRegistered)
        service.failNext = true
        let item = LaunchAtLogin(service: service)

        let turnOn = #expect(throws: LaunchAtLogin.ToggleError.self) { try item.toggle() }
        #expect(turnOn?.title == "Could not make Shush open at login")
        #expect(turnOn?.underlying is FakeLoginItemService.Failure)
        #expect(!item.presentation().isChecked)

        service.status = .enabled
        let turnOff = #expect(throws: LaunchAtLogin.ToggleError.self) { try item.toggle() }
        #expect(turnOff?.title == "Could not stop Shush opening at login")
        #expect(item.presentation().isChecked)
    }
}
