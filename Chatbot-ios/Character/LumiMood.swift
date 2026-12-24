//
//  LumiMood.swift
//  Lumi
//
//  What Lumi is doing. Every screen that shows Lumi picks one; the rig turns
//  it into motion.
//

import Foundation

enum LumiMood: String, CaseIterable, Sendable {
    /// Floating, swaying, blinking, looking around.
    case idle
    /// Hello! (splash, onboarding, greetings)
    case wave
    /// Waiting for the answer: eyes up, antenna light pulsing.
    case thinking
    /// An answer arrived, or Lumi was tapped: a little jump.
    case happy
    /// Voice mode is hearing the user: leaning in, nodding.
    case listening
    /// Voice mode is speaking: mouth moving, hands gesturing.
    case talking
}
