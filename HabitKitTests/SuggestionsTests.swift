//
//  SuggestionsTests.swift
//  HabitKitTests
//

import Foundation
import Testing
@testable import HabitKit

// MARK: - URLProtocol stub

final class StubURLProtocol: URLProtocol {
    // NEDEN statik? URLSession protokol sınıfını kendisi örnekliyor; yanıtı dışarıdan
    // vermenin tek yolu bu. Bu yüzden kullanan suite .serialized çalışıyor.
    nonisolated(unsafe) static var handler: ((URLRequest) throws -> (HTTPURLResponse, Data))?
    nonisolated(unsafe) static var lastRequestBody: Data?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        // URLSession body'yi stream'e taşıyor; testlerde kontrol edebilmek için okuyoruz.
        Self.lastRequestBody = request.httpBody ?? request.httpBodyStream.map(Self.read)
        do {
            guard let handler = Self.handler else { throw URLError(.badServerResponse) }
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}

    private static func read(_ stream: InputStream) -> Data {
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            data.append(buffer, count: count)
        }
        return data
    }
}

// MARK: - Remote service

extension RemoteHabitSuggestionService {
    /// Testlerde kısa yol: dil "en", alışkanlık yok.
    func suggestions(count: Int, goal: String?, habits: [HabitActivity] = []) async throws -> HabitSuggestionBatch {
        try await suggestions(for: HabitSuggestionRequest(count: count, goal: goal, language: "en", habits: habits))
    }
}

@MainActor
@Suite("Remote Suggestion Service", .serialized)
struct RemoteSuggestionServiceTests {
    private let baseURL = URL(string: "http://localhost:8000")!
    static let installID = "6F9619FF-8B86-D011-B42D-00C04FC964FF"

    private func makeService(validSymbols: Set<String> = ["figure.walk", "moon.fill"]) -> RemoteHabitSuggestionService {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubURLProtocol.self]
        return RemoteHabitSuggestionService(
            baseURL: baseURL,
            installID: Self.installID,
            session: URLSession(configuration: configuration),
            symbolValidator: SymbolValidator { validSymbols.contains($0) }
        )
    }

    private func respond(status: Int, json: String = "{}") {
        StubURLProtocol.handler = { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: status,
                                           httpVersion: nil, headerFields: nil)!
            return (response, Data(json.utf8))
        }
    }

    private func sentBody() throws -> [String: Any] {
        let data = try #require(StubURLProtocol.lastRequestBody)
        return try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
    }

    @Test("Decodes suggestions and maps color and icon")
    func decodesSuggestions() async throws {
        var capturedRequest: URLRequest?
        StubURLProtocol.handler = { request in
            capturedRequest = request
            let json = """
            {"suggestions": [
              {"name": "Evening walk", "icon": "figure.walk", "color": "#34C759",
               "description": "20 minutes", "reason": "Helps sleep"},
              {"name": "Journal", "icon": "not.a.real.symbol", "color": "#5856D6",
               "description": "One line", "reason": "Clears the mind"}
            ]}
            """
            let response = HTTPURLResponse(url: request.url!, statusCode: 200,
                                           httpVersion: nil, headerFields: nil)!
            return (response, Data(json.utf8))
        }

        let suggestions = try await makeService().suggestions(count: 3, goal: "sleep better").suggestions

        let request = try #require(capturedRequest)
        #expect(request.httpMethod == "POST")
        #expect(request.url?.absoluteString == "http://localhost:8000/api/suggestions")
        #expect(request.value(forHTTPHeaderField: "Content-Type") == "application/json")
        let body = try sentBody()
        #expect(body["count"] as? Int == 3)
        #expect(body["goal"] as? String == "sleep better")

        #expect(suggestions.count == 2)
        #expect(suggestions[0].name == "Evening walk")
        #expect(suggestions[0].color == .green)
        #expect(suggestions[0].icon == "figure.walk")
        #expect(suggestions[0].details == "20 minutes")
        #expect(suggestions[0].reason == "Helps sleep")
        #expect(suggestions[1].icon == "star.fill")
        #expect(suggestions[1].color == .indigo)
    }

    @Test("Suggestions without a name are dropped")
    func dropsNamelessSuggestions() async throws {
        respond(status: 200, json: """
        {"suggestions": [{"name": "  ", "icon": "moon.fill", "color": "#000000"},
                         {"name": "Read", "color": "nope"}]}
        """)

        let suggestions = try await makeService().suggestions(count: 3, goal: nil).suggestions

        #expect(suggestions.map(\.name) == ["Read"])
        #expect(suggestions[0].color == .blue)
        #expect(suggestions[0].icon == "star.fill")
        #expect(suggestions[0].reason == "")
    }

    @Test("Empty goal is sent as null", arguments: [nil, "", "   "] as [String?])
    func emptyGoalIsNull(goal: String?) async throws {
        respond(status: 200, json: #"{"suggestions": []}"#)

        _ = try await makeService().suggestions(count: 3, goal: goal)

        let body = try sentBody()
        #expect(body.keys.contains("goal"))
        #expect(body["goal"] is NSNull)
    }

    @Test("Goal longer than the limit is truncated")
    func longGoalIsTruncated() async throws {
        respond(status: 200, json: #"{"suggestions": []}"#)

        _ = try await makeService().suggestions(count: 3, goal: String(repeating: "a", count: 400))

        let goal = try #require(try sentBody()["goal"] as? String)
        #expect(goal.count == HabitSuggestionPolicy.goalMaxLength)
    }

    @Test("Goal limit counts Unicode scalars like the server")
    func goalLimitCountsScalars() async throws {
        respond(status: 200, json: #"{"suggestions": []}"#)
        let family = "👨‍👩‍👧‍👦" // 1 Character, 7 scalars
        _ = try await makeService().suggestions(count: 3, goal: String(repeating: family, count: 50))
        let goal = try #require(try sentBody()["goal"] as? String)
        #expect(goal.unicodeScalars.count == 294)
        #expect(goal == String(repeating: family, count: 42))
    }

    @Test("Sends the install ID and reads the remaining quota")
    func installIDAndQuota() async throws {
        var captured: URLRequest?
        StubURLProtocol.handler = { request in
            captured = request
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil,
                                           headerFields: ["X-Quota-Remaining": "3"])!
            return (response, Data(#"{"suggestions": []}"#.utf8))
        }
        let batch = try await makeService().suggestions(count: 3, goal: nil)
        #expect(captured?.value(forHTTPHeaderField: "X-Install-ID") == Self.installID)
        #expect(batch.remainingToday == 3)
    }

    @Test("No quota header means nothing to show")
    func missingQuota() async throws {
        respond(status: 200, json: #"{"suggestions": []}"#)
        let batch = try await makeService().suggestions(count: 3, goal: nil)
        #expect(batch.remainingToday == nil)
    }

    @Test("Body holds only count, goal, language and habit name with day counts")
    func requestBodyShape() async throws {
        respond(status: 200, json: #"{"suggestions": []}"#)
        _ = try await makeService().suggestions(count: 3, goal: "sleep", habits: [
            HabitActivity(name: "Walk", completedDays: 4, totalDays: 7)
        ])
        let body = try sentBody()
        #expect(Set(body.keys) == ["count", "goal", "language", "habits"])
        #expect(body["language"] as? String == "en")
        let habits = try #require(body["habits"] as? [[String: Any]])
        #expect(habits.count == 1)
        #expect(Set(habits[0].keys) == ["name", "completed_days", "total_days"])
        #expect(habits[0]["name"] as? String == "Walk")
        #expect(habits[0]["completed_days"] as? Int == 4)
        #expect(habits[0]["total_days"] as? Int == 7)
    }

    @Test("support_message comes through without suggestions")
    func supportMessage() async throws {
        respond(status: 200, json: #"{"suggestions": [], "support_message": "Please reach out to someone you trust."}"#)
        let batch = try await makeService().suggestions(count: 3, goal: nil)
        #expect(batch.supportMessage == "Please reach out to someone you trust.")
        #expect(batch.suggestions.isEmpty)
    }

    @Test("Null or blank support_message is ignored", arguments: ["null", #""  ""#])
    func noSupportMessage(value: String) async throws {
        respond(status: 200, json: #"{"suggestions": [], "support_message": "# + value + "}")
        #expect(try await makeService().suggestions(count: 3, goal: nil).supportMessage == nil)
    }

    @Test("Sources become web links, one per domain")
    func sources() async throws {
        respond(status: 200, json: """
        {"suggestions": [
          {"name": "Walk", "icon": "figure.walk", "color": "#34C759", "description": "", "reason": "",
           "sources": ["https://www.cdc.gov/a", "https://www.cdc.gov/b", "javascript:alert(1)", "not a url",
                       "https://nih.gov/x"]},
          {"name": "Read", "icon": "moon.fill", "color": "#34C759", "description": "", "reason": ""}
        ]}
        """)
        let suggestions = try await makeService().suggestions(count: 3, goal: nil).suggestions
        #expect(suggestions[0].sources.map(\.absoluteString) == ["https://www.cdc.gov/a", "https://nih.gov/x"])
        #expect(suggestions[1].sources.isEmpty)
    }

    @Test("429 is today's limit, not a generic failure")
    func tooManyRequests() async throws {
        respond(status: 429)
        await #expect(throws: HabitSuggestionError.dailyLimitReached) {
            try await makeService().suggestions(count: 3, goal: nil)
        }
    }

    @Test("HTTP errors map to domain errors", arguments: [
        (503, HabitSuggestionError.serviceUnavailable),
        (422, HabitSuggestionError.invalidRequest),
        (500, HabitSuggestionError.invalidResponse)
    ])
    func httpErrors(status: Int, expected: HabitSuggestionError) async {
        respond(status: status, json: #"{"detail": "error"}"#)

        await #expect(throws: expected) {
            try await makeService().suggestions(count: 3, goal: nil)
        }
    }

    @Test("Malformed JSON maps to invalidResponse")
    func malformedJSON() async {
        respond(status: 200, json: "not json")

        await #expect(throws: HabitSuggestionError.invalidResponse) {
            try await makeService().suggestions(count: 3, goal: nil)
        }
    }

    @Test("Timeout maps to timedOut")
    func timeout() async {
        StubURLProtocol.handler = { _ in throw URLError(.timedOut) }

        await #expect(throws: HabitSuggestionError.timedOut) {
            try await makeService().suggestions(count: 3, goal: nil)
        }
    }

    @Test("Unreachable server maps to network")
    func unreachable() async {
        StubURLProtocol.handler = { _ in throw URLError(.cannotConnectToHost) }

        await #expect(throws: HabitSuggestionError.network) {
            try await makeService().suggestions(count: 3, goal: nil)
        }
    }
}

// MARK: - Mapping

@Suite("Suggestion Mapping")
struct SuggestionMappingTests {

    @Test("Hex color maps to nearest habit color", arguments: [
        ("#34C759", HabitColor.green),
        ("#FF3B30", .red),
        ("#007AFF", .blue),
        ("#5856D6", .indigo),
        ("#4B0082", .indigo),
        ("ffcc00", .yellow),
        ("#FF2D55", .pink),
        ("#00C7BE", .mint),
        ("#FF8C00", .orange),
        ("#AF52DE", .purple)
    ])
    func nearestColor(hex: String, expected: HabitColor) {
        #expect(HexColorMapper.nearestColor(to: hex) == expected)
    }

    @Test("Invalid hex falls back to blue", arguments: ["", "#12345", "#GGGGGG", "red"] as [String])
    func invalidHex(hex: String) {
        #expect(HexColorMapper.nearestColor(to: hex) == .blue)
    }

    @Test("Unknown symbol falls back to star.fill")
    func symbolFallback() {
        let validator = SymbolValidator { $0 == "moon.fill" }

        #expect(validator.resolve("moon.fill") == "moon.fill")
        #expect(validator.resolve(" moon.fill ") == "moon.fill")
        #expect(validator.resolve("made.up.symbol") == "star.fill")
        #expect(validator.resolve(nil) == "star.fill")
    }

    @Test("System validator recognizes real SF Symbols")
    func systemValidator() {
        #expect(SymbolValidator.system.resolve("figure.run") == "figure.run")
        #expect(SymbolValidator.system.resolve("definitely.not.a.symbol") == "star.fill")
    }

    @Test("Base URL comes from environment before Info.plist")
    func baseURLResolution() {
        let info: [String: Any] = ["HabitAPIBaseURL": "http://localhost:8000"]

        #expect(AppConfig.resolveBaseURL(environment: [:], info: info)?.absoluteString == "http://localhost:8000")
        #expect(AppConfig.resolveBaseURL(
            environment: ["HABIT_API_BASE_URL": "http://192.168.1.20:8000"], info: info
        )?.absoluteString == "http://192.168.1.20:8000")
        #expect(AppConfig.resolveBaseURL(environment: [:], info: nil) == nil)
        #expect(AppConfig.resolveBaseURL(environment: [:], info: ["HabitAPIBaseURL": "  "]) == nil)
        #expect(AppConfig.resolveBaseURL(environment: [:], info: ["HabitAPIBaseURL": "localhost:8000"]) == nil)
    }
}

// MARK: - ViewModel

@MainActor
@Suite("Suggestions ViewModel")
struct SuggestionsViewModelTests {

    private func makeViewModel(
        service: FakeHabitSuggestionService,
        existingHabits: Int = 0
    ) -> (SuggestionsViewModel, FakeHabitRepository) {
        let habits = (0..<existingHabits).map { Habit(name: "Habit \($0)", icon: "star.fill", color: .blue) }
        let repository = FakeHabitRepository(habits: habits)
        let useCase = AddHabitUseCase(repository: repository, entitlements: FakeEntitlementService())
        return (SuggestionsViewModel(service: service, addHabitUseCase: useCase,
                                     consent: AIConsent(defaults: nil, initial: true)), repository)
    }

    @Test("Loaded suggestions are shown")
    func loaded() async {
        let service = FakeHabitSuggestionService()
        let (viewModel, _) = makeViewModel(service: service)
        viewModel.goal = "sleep better"

        await viewModel.fetch().value

        #expect(viewModel.state == .loaded(FakeHabitSuggestionService.samples))
        #expect(service.requests.first?.count == 3)
        #expect(service.requests.first?.goal == "sleep better")
    }

    @Test("Empty response shows empty state")
    func emptyResponse() async {
        let (viewModel, _) = makeViewModel(service: FakeHabitSuggestionService(result: .success([])))

        await viewModel.fetch().value

        #expect(viewModel.state == .empty)
    }

    @Test("Goal is capped at 300 characters")
    func goalIsCapped() {
        let (viewModel, _) = makeViewModel(service: FakeHabitSuggestionService())

        viewModel.goal = String(repeating: "x", count: 350)

        #expect(viewModel.goal.count == 300)
    }

    @Test("Cancel returns to idle without an error")
    func cancelReturnsToIdle() async {
        let (viewModel, _) = makeViewModel(service: FakeHabitSuggestionService(delay: .seconds(30)))

        let task = viewModel.fetch()
        #expect(viewModel.state == .loading)

        viewModel.cancel()
        await task.value

        #expect(viewModel.state == .idle)
        #expect(viewModel.failureMessage == nil)
    }

    @Test("Remaining quota is shown when the server sends it")
    func remainingQuota() async {
        let service = FakeHabitSuggestionService()
        service.remainingToday = 3
        let (viewModel, _) = makeViewModel(service: service)
        await viewModel.fetch().value
        #expect(viewModel.remainingText == "3 AI suggestions left today")

        service.remainingToday = 1
        await viewModel.fetch().value
        #expect(viewModel.remainingText == "1 AI suggestion left today")

        service.remainingToday = nil
        await viewModel.fetch().value
        #expect(viewModel.remainingText == nil)
    }

    @Test("429 shows today's limit message, not the generic failure")
    func dailyLimit() async {
        let (viewModel, _) = makeViewModel(service: FakeHabitSuggestionService(result: .failure(.dailyLimitReached)))
        await viewModel.fetch().value
        #expect(viewModel.isDailyLimitReached)
        #expect(viewModel.failureMessage == "You've used today's AI suggestions. Try again tomorrow.")
        #expect(viewModel.remainingText == "0 AI suggestions left today")
    }

    @Test("Failure shows error and retry succeeds")
    func failureThenRetry() async {
        let service = FakeHabitSuggestionService(result: .failure(.serviceUnavailable))
        let (viewModel, _) = makeViewModel(service: service)

        await viewModel.fetch().value
        #expect(viewModel.state == .failed(.serviceUnavailable))
        #expect(viewModel.failureMessage != nil)

        service.result = .success(FakeHabitSuggestionService.samples)
        await viewModel.fetch().value
        #expect(viewModel.state == .loaded(FakeHabitSuggestionService.samples))
    }

    @Test("Adding a suggestion saves it as a habit")
    func addSuggestion() async throws {
        let (viewModel, repository) = makeViewModel(service: FakeHabitSuggestionService())
        let suggestion = try #require(FakeHabitSuggestionService.samples.first)

        await viewModel.add(suggestion)

        #expect(viewModel.isAdded(suggestion))
        #expect(repository.storedHabits.map(\.name) == [suggestion.name])
        #expect(repository.storedHabits.first?.color == suggestion.color)
        #expect(repository.storedHabits.first?.icon == suggestion.icon)
    }

    @Test("Add at free limit is rejected")
    func addAtLimit() async throws {
        let (viewModel, repository) = makeViewModel(service: FakeHabitSuggestionService(), existingHabits: 3)
        let suggestion = try #require(FakeHabitSuggestionService.samples.first)

        await viewModel.add(suggestion)

        #expect(viewModel.limitReached)
        #expect(viewModel.isAdded(suggestion) == false)
        #expect(repository.storedHabits.count == 3)
    }
}
