/// Gives tasks that were just started the chance to run until they next wait for something.
///
/// Used before releasing a held network response, so that every caller is really waiting on it.
/// A test using this cannot fail falsely; at worst a caller arrives late and finds the result cached.
func letStartedTasksRun() async {
    for _ in 0..<500 {
        await Task.yield()
    }
}
