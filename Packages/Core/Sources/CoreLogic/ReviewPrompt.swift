public enum ReviewPromptPolicy {
    public static func shouldAsk(successfulSummaries: Int, hasSharedOrCopied: Bool, sessionCount: Int, alreadyAsked: Bool) -> Bool {
        !alreadyAsked && successfulSummaries >= 3 && hasSharedOrCopied && sessionCount > 1
    }
}
