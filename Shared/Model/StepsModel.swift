import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Breaking a big task ("plan the holiday") into a few small ones, with Apple's on-device
/// language model. The title is read only once the person has said it may be, and only on
/// the device. Where the model isn't available, the choice isn't offered.
@MainActor
enum StepsModel {
    static var isAvailable: Bool { PhraseModel.isAvailable }

    /// The steps the model suggests for the title, tidied; nil if it has none.
    static func suggest(for title: String) async -> [String]? {
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *), isAvailable {
            let session = LanguageModelSession(instructions: """
                You break one to-do item into a few small, concrete steps a person can each do \
                in one go. Write each step as a short to-do, at most eight words, without \
                numbering, in the language the item is written in. If the item is already one \
                small step, give just two steps.
                """)
            guard let reply = try? await session.respond(to: title, generating: ModelSteps.self).content else {
                return nil
            }
            let steps = tidy(reply.steps, title: title)
            return steps.count >= 2 ? steps : nil
        }
        #endif
        return nil
    }

    /// At most six, without numbering or bullets, none empty, too long, repeated or the task itself.
    nonisolated static func tidy(_ steps: [String], title: String) -> [String] {
        var seen: Set<String> = [title.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)]
        var tidied: [String] = []
        for step in steps {
            var s = step.trimmingCharacters(in: .whitespacesAndNewlines)
            s = s.replacingOccurrences(of: "^([-•*–]|\\d+[.)]|step\\s+\\d+:?)\\s*", with: "",
                                       options: [.regularExpression, .caseInsensitive])
            s = s.trimmingCharacters(in: CharacterSet(charactersIn: " .;").union(.whitespacesAndNewlines))
            guard !s.isEmpty, s.count <= 80, seen.insert(s.lowercased()).inserted else { continue }
            tidied.append(s.prefix(1).uppercased() + s.dropFirst())
            if tidied.count == 6 { break }
        }
        return tidied
    }
}

#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
@Generable
struct ModelSteps {
    @Guide(description: "Three to five small steps, in order, each a short to-do", .count(2...6))
    var steps: [String]
}
#endif

extension FinitoStore {
    /// The task becomes its steps: they take its place in the list, in order, and the task
    /// itself goes to the trash. Returns the trash entry's id, for Undo.
    @discardableResult
    func breakUp(_ id: UUID, into steps: [String]) -> UUID? {
        let steps = steps.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        guard !steps.isEmpty, task(id) != nil else { return nil }
        var anchor = id
        for step in steps {
            guard let added = add(step, after: anchor) else { continue }
            anchor = added.id
        }
        return delete(id)
    }
}
