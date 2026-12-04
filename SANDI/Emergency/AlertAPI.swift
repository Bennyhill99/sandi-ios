import CoreLocation
import Foundation

/// The text emergency contacts receive. One text for now, with the live location link
/// on the end when location sharing is on. The alert server must send the same wording.
enum AlertMessage {
    static func text(name: String, includeLocation: Bool, locationLink: String = "[live location link]") -> String {
        let who = name.trimmingCharacters(in: .whitespaces).isEmpty ? "Your contact" : name
        var text = "\(who) has activated a SANDI alarm. Please try to check in with \(who) as soon as possible. You'll get another text when \(who) is safe."
        if includeLocation { text += " See where \(who)'s phone is: \(locationLink)" }
        return text
    }
}

/// Talks to the SANDI alert server, which texts emergency contacts and hosts
/// the live location page. With no server configured it runs in demo mode.
struct AlertAPI {
    struct Delivery: Codable, Equatable {
        var phone: String
        var status: String
    }

    struct AlertResponse: Codable {
        var alertId: String
        var trackingUrl: String
        var deliveries: [Delivery]
    }

    struct SafeResponse: Codable {
        var deliveries: [Delivery]
    }

    struct Coordinate: Codable {
        var lat: Double
        var lon: Double
        var accuracy: Double

        init(_ location: CLLocation) {
            lat = location.coordinate.latitude
            lon = location.coordinate.longitude
            accuracy = location.horizontalAccuracy
        }
    }

    private struct AlertRequest: Codable {
        var name: String
        var contacts: [EmergencyContact]
        var location: Coordinate?
        var test: Bool
    }

    let baseURL: URL?

    init(serverURL: String) {
        let trimmed = serverURL.trimmingCharacters(in: .whitespaces)
        baseURL = trimmed.isEmpty ? nil : URL(string: trimmed)
    }

    var isDemoMode: Bool { baseURL == nil }

    func raiseAlert(name: String, contacts: [EmergencyContact], location: CLLocation?, test: Bool) async throws -> AlertResponse {
        guard let baseURL else {
            return AlertResponse(
                alertId: "demo-\(UUID().uuidString.prefix(8))",
                trackingUrl: "https://sandi.example/t/demo",
                deliveries: contacts.map { Delivery(phone: $0.phone, status: "demo mode, not sent") })
        }
        let body = AlertRequest(name: name, contacts: contacts, location: location.map(Coordinate.init), test: test)
        return try await post(baseURL.appendingPathComponent("v1/alerts"), body: body)
    }

    func updateLocation(alertId: String, location: CLLocation) async throws {
        guard let baseURL else { return }
        let url = baseURL.appendingPathComponent("v1/alerts/\(alertId)/location")
        let _: Empty = try await post(url, body: Coordinate(location))
    }

    func markSafe(alertId: String, contacts: [EmergencyContact]) async throws -> SafeResponse {
        guard let baseURL else {
            return SafeResponse(deliveries: contacts.map { Delivery(phone: $0.phone, status: "demo mode, not sent") })
        }
        return try await post(baseURL.appendingPathComponent("v1/alerts/\(alertId)/safe"), body: Empty())
    }

    private struct Empty: Codable {}

    private func post<Body: Encodable, Response: Decodable>(_ url: URL, body: Body) async throws -> Response {
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        if Response.self == Empty.self { return Empty() as! Response }
        return try JSONDecoder().decode(Response.self, from: data)
    }
}
