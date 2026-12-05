/// What happened to an answer the player committed.
///
/// Distinct from `AnswerOutcome` in `domain/game.dart`, which is the wire
/// response — what the server said. This is what the STAGE now knows, which
/// includes the case where the server said nothing at all.
///
/// A boolean was not enough, and the gap was found on a device: a refused
/// submission returned `false`, the renderer put the choice back to merely
/// *placed*, and the only explanation went to a notice in the Play lobby —
/// a screen the player is not on. From the stage it read as *I committed,
/// nothing happened, my choice quietly became uncommitted*.
///
/// The distinction that matters is **whether the server has this
/// participant's answer**, not whether this particular request succeeded.
/// Those are different questions whenever a response is lost, and collapsing
/// them is what makes a client ask someone to answer a round they have
/// already answered.
enum AnswerCommit {
  /// The server holds this participant's answer, and it is the one just sent.
  ///
  /// Covers the first acceptance and an idempotent retry of the same key —
  /// `app.submit_answer` treats a duplicate delivery as a no-op, so a retry
  /// after an uncertain send creates no second row and no duplicate evidence.
  committed,

  /// The server holds a **different** answer from this participant for this
  /// round: an answer locks on commit.
  ///
  /// Reconciled FORWARD, never backward. The authoritative state is that they
  /// have answered, so the stage moves to waiting on the answer the server
  /// holds. The player is not asked to answer again, and nothing here sends a
  /// different option to make the two agree.
  locked,

  /// The server was reached and refused the submission on its own terms.
  /// Retrying the same thing would be refused the same way, so the stage
  /// surfaces the failure without offering a retry.
  refused,

  /// Nothing authoritative is known: the request did not complete, or the
  /// response was lost. The choice stays the player's, and a retry of the
  /// **same** option is the recovery.
  failed;

  /// Whether the server is known to hold this participant's answer.
  bool get isCommitted =>
      this == AnswerCommit.committed || this == AnswerCommit.locked;

  /// Whether re-sending the same option is a valid recovery.
  bool get isRetryable => this == AnswerCommit.failed;
}
