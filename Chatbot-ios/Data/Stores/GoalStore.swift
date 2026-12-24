//
//  GoalStore.swift
//  Lumi
//
//  The user's goals, in `Application Support/Goals/goals.json`.
//

import Foundation
import Observation
import SwiftUI
import OSLog

@Observable
final class GoalStore {

    private(set) var goals: [Goal] = []
    private(set) var isLoaded = false

    @ObservationIgnored private let fileURL = FileStorage.directory("Goals").appendingPathComponent("goals.json")

    var active: [Goal] { goals.filter { !$0.isCompleted }.sorted { $0.createdAt > $1.createdAt } }
    var completed: [Goal] {
        goals.filter(\.isCompleted).sorted { ($0.completedAt ?? $0.createdAt) > ($1.completedAt ?? $1.createdAt) }
    }

    func load() async {
        guard !isLoaded else { return }
        let url = fileURL
        let loaded = await Task.detached(priority: .userInitiated) { () -> [Goal] in
            guard let data = try? Data(contentsOf: url) else { return [] }
            return (try? FileStorage.makeDecoder().decode([Goal].self, from: data)) ?? []
        }.value
        goals = loaded
        isLoaded = true
    }

    func goal(id: UUID) -> Goal? { goals.first { $0.id == id } }

    func save(_ goal: Goal) {
        withAnimation(AppAnimation.bouncy) {
            if let index = goals.firstIndex(where: { $0.id == goal.id }) {
                goals[index] = goal
            } else {
                goals.insert(goal, at: 0)
            }
        }
        persist()
    }

    func update(_ id: UUID, _ change: (inout Goal) -> Void) {
        guard var goal = goal(id: id) else { return }
        change(&goal)
        save(goal)
    }

    /// Ticks a goal done or not done.
    func toggleCompleted(_ id: UUID) {
        update(id) { goal in
            goal.isCompleted.toggle()
            goal.completedAt = goal.isCompleted ? .now : nil
        }
    }

    func toggleStep(_ stepID: UUID, in goalID: UUID) {
        update(goalID) { goal in
            guard let index = goal.steps.firstIndex(where: { $0.id == stepID }) else { return }
            goal.steps[index].isDone.toggle()
        }
    }

    func delete(_ id: UUID) {
        withAnimation(AppAnimation.standard) { goals.removeAll { $0.id == id } }
        persist()
    }

    func deleteCompleted() {
        withAnimation(AppAnimation.standard) { goals.removeAll(where: \.isCompleted) }
        persist()
    }

    private func persist() {
        do {
            let data = try FileStorage.makeEncoder().encode(goals)
            FileStorage.write(data, to: fileURL)
        } catch {
            AppLog.storage.error("Encode goals failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
