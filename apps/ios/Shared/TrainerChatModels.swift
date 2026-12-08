import Foundation

struct TrainerChatMessage: Codable, Identifiable, Equatable, Sendable {
    enum Role: String, Codable, Sendable {
        case user
        case coach
    }

    var id: UUID
    var role: Role
    var body: String
    var createdAt: Date
    var blocks: [TrainerChatBlock]

    init(
        id: UUID = UUID(),
        role: Role,
        body: String,
        createdAt: Date = .now,
        blocks: [TrainerChatBlock] = []
    ) {
        self.id = id
        self.role = role
        self.body = body
        self.createdAt = createdAt
        self.blocks = blocks
    }

    var plainText: String {
        var lines = [body]
        for block in blocks {
            if !block.title.isEmpty { lines.append(block.title) }
            for row in block.rows {
                let extra = row.note.isEmpty ? "" : " \(row.note)"
                lines.append("\(row.label): \(row.value)\(extra)")
            }
        }
        return lines.filter { !$0.isEmpty }.joined(separator: "\n")
    }

    enum CodingKeys: String, CodingKey {
        case id, role, body, createdAt, blocks
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        role = try container.decode(Role.self, forKey: .role)
        body = try container.decode(String.self, forKey: .body)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        blocks = try container.decodeIfPresent([TrainerChatBlock].self, forKey: .blocks) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(role, forKey: .role)
        try container.encode(body, forKey: .body)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(blocks, forKey: .blocks)
    }
}

struct TrainerChatBlock: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var kind: String
    var title: String
    var rows: [TrainerChatFact]

    init(id: UUID = UUID(), kind: String, title: String, rows: [TrainerChatFact]) {
        self.id = id
        self.kind = kind
        self.title = title
        self.rows = rows
    }
}

struct TrainerChatFact: Codable, Equatable, Sendable, Identifiable {
    var id: UUID
    var label: String
    var value: String
    var note: String

    init(id: UUID = UUID(), label: String, value: String, note: String = "") {
        self.id = id
        self.label = label
        self.value = value
        self.note = note
    }
}
