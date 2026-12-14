/// Gives tasks that were just started the chance to run until they next wait for something.
///
/// Used before releasing a held network response, so that every caller is really waiting on it.
/// A test using this cannot fail falsely; at worst a caller arrives late and finds the result cached.
func letStartedTasksRun() async {
    for _ in 0..<500 {
        await Task.yield()
    }
}

/// Returns once `condition` holds. For results that arrive from a task the code under test started itself.
/// A test using this carries a time limit, so a result that never comes fails the test:
/// the time limit cancels the test, and every waiting helper stops when it is cancelled.
@MainActor
func waitUntil(_ condition: () -> Bool) async {
    while !condition(), !Task.isCancelled {
        await Task.yield()
    }
}
