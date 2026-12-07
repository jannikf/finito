import Foundation

extension FinitoStore {
    /// A task as typed, its words understood: "call mum tomorrow" is "Call mum", planned for
    /// tomorrow. `understands` false adds the words as they are.
    @discardableResult
    func addTyped(_ raw: String, after anchor: UUID? = nil, understands: Bool = true) -> (task: TaskItem, phrase: TaskPhrase)? {
        let phrase = understands ? TaskPhrase.parse(raw, today: now(), calendar: calendar) : TaskPhrase(title: raw)
        guard let added = add(phrase.title, after: anchor) else { return nil }
        apply(phrase, to: added.id)
        return (task(added.id) ?? laterTask(added.id) ?? added, phrase)
    }

    /// Sets what `phrase` understood on the task, as far as Advanced allows. A repeat that isn't due today plans the task
    /// for its first day, so it waits on the Later list until then.
    func apply(_ phrase: TaskPhrase, to id: UUID) {
        if let minutes = phrase.estimate, Feature.estimates.isOn { setEstimate(id, minutes: minutes) }
        // A day or Someday only while that's turned on in Advanced; the words still come off.
        var plan = phrase.plan.flatMap { $0 == .someday ? (Feature.someday.isOn ? $0 : nil)
                                                        : (Feature.laterDays.isOn ? $0 : nil) }
        if let rule = phrase.rule {
            setRepeat(id, to: rule)
            if plan == nil, !rule.isDue(on: today, calendar: calendar) {
                plan = .on(rule.nextDue(onOrAfter: today, calendar: calendar), calendar: calendar)
            }
        }
        if let plan { setPlan(id, to: plan) }
    }

    /// For VoiceOver and the confirmation: "Added Call mum for tomorrow".
    func addedSentence(_ task: TaskItem, _ phrase: TaskPhrase) -> String {
        if let plan = task.plan {
            return String(localized: "Added \(task.title) for \(plan.label(calendar: calendar, today: today))")
        }
        return String(localized: "Added \(task.title)")
    }
}
