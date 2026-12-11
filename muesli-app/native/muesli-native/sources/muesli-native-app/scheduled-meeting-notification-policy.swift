// ───────────────────────────────────────────────────────────────
// MODULE: Scheduled Meeting Notification Policy
// ───────────────────────────────────────────────────────────────
import Foundation

enum ScheduledMeetingNotificationPolicy {
    enum AutoRecordDecision: Equatable {
        case keepCurrentRecording
        case askBeforeRecording
        case startRecording
        case recordDetectedCall
    }

    static func autoRecordDecision(
        isRecording: Bool,
        hasDetectedCall: Bool,
        detectedCallMatchesEvent: Bool,
        hasCallAssertion: Bool?
    ) -> AutoRecordDecision {
        if isRecording { return .keepCurrentRecording }
        // A call in the event's own room is the meeting the user asked to record. Any other
        // live call may be a different conversation, so it still asks first.
        if hasDetectedCall && detectedCallMatchesEvent { return .recordDetectedCall }
        if hasDetectedCall || hasCallAssertion != false { return .askBeforeRecording }
        return .startRecording
    }

    /// Whether a detected call starts recording without the prompt. Calendar auto-record covers
    /// any platform once the call's room matches a running or imminent calendar event, so a late
    /// join past the start window is still recorded. A call matching no event keeps the prompt.
    static func shouldAutoRecordDetectedCall(
        autoRecordsCalendarMeetings: Bool,
        autoRecordsPlatform: Bool,
        matchesCalendarEvent: Bool,
        alreadyAttempted: Bool,
        isRecording: Bool,
        isShowingCalendarNotification: Bool
    ) -> Bool {
        guard !alreadyAttempted, !isRecording, !isShowingCalendarNotification else { return false }
        return autoRecordsPlatform || (autoRecordsCalendarMeetings && matchesCalendarEvent)
    }

    static func shouldNotifyAboutRecordingConflict(recordingRoom: String?, scheduledRoom: String?) -> Bool {
        guard let recordingRoom, let scheduledRoom else { return true }
        return recordingRoom != scheduledRoom
    }

    static let defaultLeadTime: TimeInterval = 0
    static let startPromptGracePeriod: TimeInterval = 90
    static let autoRecordGracePeriod: TimeInterval = 600

    static func upcomingCandidates(
        from events: [UnifiedCalendarEvent],
        now: Date,
        hiddenEventIDs: Set<String>,
        leadTime: TimeInterval = defaultLeadTime
    ) -> [UnifiedCalendarEvent] {
        guard leadTime > 0 else {
            return events
                .filter { event in
                    shouldShowStartTimePrompt(
                        for: event,
                        now: now,
                        hiddenEventIDs: hiddenEventIDs
                    )
                }
                .sorted { $0.startDate < $1.startDate }
        }

        let windowEnd = now.addingTimeInterval(leadTime)
        return events
            .filter { event in
                shouldShowUpcomingPrompt(
                    for: event,
                    now: now,
                    windowEnd: windowEnd,
                    hiddenEventIDs: hiddenEventIDs
                )
            }
            .sorted { $0.startDate < $1.startDate }
    }

    static func autoRecordCandidates(
        from events: [UnifiedCalendarEvent],
        now: Date,
        hiddenEventIDs: Set<String>,
        gracePeriod: TimeInterval = startPromptGracePeriod
    ) -> [UnifiedCalendarEvent] {
        // Auto-record follows the same joinable-meeting eligibility as scheduled prompts,
        // but it always waits until the event start window instead of using reminder lead time.
        // A grace period longer than the start prompt window never selects an ended event.
        events
            .filter { event in
                shouldShowStartTimePrompt(
                    for: event,
                    now: now,
                    hiddenEventIDs: hiddenEventIDs,
                    gracePeriod: gracePeriod
                ) && (gracePeriod <= startPromptGracePeriod || now < event.endDate)
            }
            .sorted { $0.startDate < $1.startDate }
    }

    static func lateAutoRecordEvents(
        from events: [UnifiedCalendarEvent],
        now: Date,
        hiddenEventIDs: Set<String>
    ) -> [UnifiedCalendarEvent] {
        // The recording conflict notice covers events inside the start prompt window. Events that started
        // before it but inside the auto-record window have no other handler, so a running recording marks them.
        autoRecordCandidates(
            from: events,
            now: now,
            hiddenEventIDs: hiddenEventIDs,
            gracePeriod: autoRecordGracePeriod
        )
        .filter { $0.startDate <= now.addingTimeInterval(-startPromptGracePeriod) }
    }

    static func shouldShowUpcomingPrompt(
        for event: UnifiedCalendarEvent,
        now: Date,
        windowEnd: Date,
        hiddenEventIDs: Set<String>
    ) -> Bool {
        guard isJoinableMeeting(event, hiddenEventIDs: hiddenEventIDs) else { return false }
        return event.startDate > now && event.startDate <= windowEnd
    }

    static func shouldShowStartTimePrompt(
        for event: UnifiedCalendarEvent,
        now: Date,
        hiddenEventIDs: Set<String>,
        gracePeriod: TimeInterval = startPromptGracePeriod
    ) -> Bool {
        guard isJoinableMeeting(event, hiddenEventIDs: hiddenEventIDs) else { return false }
        return event.startDate <= now && event.startDate > now.addingTimeInterval(-gracePeriod)
    }

    static func shouldShowStartingNowPrompt(meetingURL: URL?) -> Bool {
        meetingURL != nil
    }

    static func startingNowCandidate(
        from events: [UnifiedCalendarEvent],
        eventID: String,
        startDate: Date,
        hiddenEventIDs: Set<String>
    ) -> UnifiedCalendarEvent? {
        events.first { event in
            event.id == eventID
                && Int(event.startDate.timeIntervalSince1970) == Int(startDate.timeIntervalSince1970)
                && isJoinableMeeting(event, hiddenEventIDs: hiddenEventIDs)
        }
    }

    static func isJoinableMeeting(
        _ event: UnifiedCalendarEvent,
        hiddenEventIDs: Set<String>
    ) -> Bool {
        event.meetingURL != nil
            && !event.isAllDay
            && !hiddenEventIDs.contains(event.id)
    }
}
