import Foundation
import Network
import PlacementCore
setvbuf(stdout, nil, _IONBF, 0)
@MainActor func go() async {
  func wait(_ s: Double, _ c: () -> Bool) async -> Bool { for _ in 0..<Int(s*20) { if c() { return true }; try? await Task.sleep(for: .milliseconds(50)) }; return c() }
  let inv = Invitation()
  var got: [RemoteCommand] = []
  let seat = Seat(inv, screen: SeatScreen(title: "A", step: "1")) { got.append($0) }
  seat.open()
  let remote = Remote(inv); remote.open()
  let t = ContinuousClock.now
  print("joined", await wait(15) { seat.joined && remote.screen?.title == "A" }, ContinuousClock.now - t, "blocked", seat.blocked)
  seat.screen.title = "B"; print("update", await wait(3) { remote.screen?.title == "B" })
  remote.send(.start); print("command", await wait(3) { got == [.start] }, got)
  // big screen
  seat.screen.lines = (0..<400).map { "Line \($0) " + String(repeating: "x", count: 100) }
  print("big", await wait(3) { remote.screen?.lines.count == 400 })
  // wrong key, same name
  let bad = Invitation(link: URL(string: inv.link.absoluteString.dropLast(64) + String(repeating: "0", count: 64))!)!
  let stranger = Remote(bad); stranger.open()
  print("stranger got in", await wait(8) { stranger.screen != nil }, "still joined", seat.joined, "got", got)
  stranger.close()
  let t2 = ContinuousClock.now
  remote.close(); print("lost", await wait(8) { !seat.joined }, ContinuousClock.now - t2)
  let again = Remote(inv); again.open()
  print("rejoined", await wait(10) { again.screen != nil && seat.joined })
  seat.close(); print("remote sees seat gone", await wait(8) { again.screen == nil })
  exit(0)
}
Task { @MainActor in await go() }
RunLoop.main.run()
