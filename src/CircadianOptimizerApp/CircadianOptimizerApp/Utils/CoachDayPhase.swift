import Foundation
import SwiftUI

// MARK: - Coach Day Phase
/// The part of the person's day, based on their usual wake time and bedtime.
/// Used by the Today screen to show one gentle, timely suggestion instead of numbers.
enum CoachDayPhase {
    case morningAnchor
    case peakFocus
    case afternoonDip
    case secondWind
    case eveningWindDown
    case rest

    static func current(now: Date = Date(), wakeTime: Date, sleepTime: Date) -> CoachDayPhase {
        let calendar = Calendar.current
        func minutes(_ date: Date) -> Int {
            calendar.component(.hour, from: date) * 60 + calendar.component(.minute, from: date)
        }

        let wake = minutes(wakeTime)
        var bed = minutes(sleepTime)
        if bed <= wake { bed += 24 * 60 }   // bedtime after midnight

        var current = minutes(now)
        if current < wake { current += 24 * 60 }   // after midnight, before waking

        switch current - wake {
        case ..<(3 * 60): return .morningAnchor
        case ..<(6 * 60): return .peakFocus
        case ..<(9 * 60): return .afternoonDip
        default: break
        }
        if current < bed - 90 { return .secondWind }
        if current < bed { return .eveningWindDown }
        return .rest
    }

    var title: LocalizedStringKey {
        switch self {
        case .morningAnchor: return "Morning anchor"
        case .peakFocus: return "Your focus window"
        case .afternoonDip: return "Afternoon dip"
        case .secondWind: return "Second wind"
        case .eveningWindDown: return "Time to wind down"
        case .rest: return "Rest time"
        }
    }

    var message: LocalizedStringKey {
        switch self {
        case .morningAnchor:
            return "A few minutes of daylight now helps you feel sleepy at the right time tonight."
        case .peakFocus:
            return "This is often a good time for the work that matters most to you."
        case .afternoonDip:
            return "Feeling slower now is normal. A short walk outside can help more than another coffee."
        case .secondWind:
            return "A good time for movement, errands, or time with people you care about."
        case .eveningWindDown:
            return "Dimmer lights and a slower pace now make tonight's sleep easier."
        case .rest:
            return "Still up? That's okay. Something calm and low-light can help you drift off."
        }
    }

    var icon: String {
        switch self {
        case .morningAnchor: return "sunrise.fill"
        case .peakFocus: return "sun.max.fill"
        case .afternoonDip: return "cup.and.saucer.fill"
        case .secondWind: return "figure.walk"
        case .eveningWindDown: return "sunset.fill"
        case .rest: return "moon.stars.fill"
        }
    }
}
