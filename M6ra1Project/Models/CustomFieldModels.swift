//
//  CustomFieldModels.swift
//  M6ra1Project
//

import Foundation

enum CustomFieldKind: String, Codable, CaseIterable, Hashable {
    case text
    case number
    case date
    case flag
}

struct CustomFieldDefinition: Identifiable, Codable, Hashable, Equatable {
    let id: UUID
    var name: String
    var kind: CustomFieldKind

    init(id: UUID = UUID(), name: String, kind: CustomFieldKind = .text) {
        self.id = id
        self.name = name
        self.kind = kind
    }
}
