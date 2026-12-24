.pragma library

// The "if busy, remember one request; on exit, drain it" Process lifecycle,
// shared by the services that used to hand-roll it with per-service flags.
// `running` in the state is the single source of truth for liveness, so the
// QML side must not overwrite it from the Process's own flag: a run whose
// starter was deferred one tick (the drain's Qt.callLater) still counts as
// running, and a request landing in that tick queues instead of starting.
// Every function takes the state in and returns the next state plus what the
// caller should do (start / retry), so the QML wrapper stays a one-line
// delegate.

function outcome(state, changes, extra) {
    return Object.assign({ state: Object.assign({}, state, changes), start: false, arg: undefined }, extra);
}

function start(state, arg, changes) {
    return outcome(state, Object.assign({ running: true, pending: false, pendingArg: undefined, arg: arg }, changes),
        { start: true, arg: arg });
}

function initial() {
    return { running: false, pending: false, pendingArg: undefined, arg: undefined, attempts: 0 };
}

// arg is the request payload the starter receives.
function request(state, arg) {
    return state.running
        ? outcome(state, { pending: true, pendingArg: arg }) : start(state, arg, { attempts: 0 });
}

// The run ended. If something is queued (a later request, an already
// deferred starter, or the replay of a bounded retry) it drains now and wins
// over a retry. Otherwise success clears the retry budget and a failure
// inside the budget signals a retry of the same arg; the caller arms its own
// delay and calls release().
function exited(state, ok, opts) {
    if (state.pending)
        return Object.assign(start(state, state.pendingArg, { attempts: 0 }), { retry: false });
    // The retry waits for the caller's delay, so the slot is free until
    // release() takes it again.
    if (!ok && state.attempts < (opts?.maxRetries || 0))
        return outcome(state,
            { running: false, pending: true, pendingArg: state.arg, attempts: state.attempts + 1 },
            { retry: true });
    return outcome(state, { running: false, arg: undefined }, { retry: false });
}

// Start the held request now (the retry delay fired). Does not
// touch the retry count: the retry must keep its budget, only a fresh
// request resets it.
function release(state) {
    return state.running || !state.pending ? outcome(state) : start(state, state.pendingArg);
}

function resetAttempts(state) {
    return Object.assign({}, state, { attempts: 0 });
}
