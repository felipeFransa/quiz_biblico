import AVFoundation

final class SoundPlayer {
    private var players: [String: AVAudioPlayer] = [:]

    func play(_ name: String) {
        if players.isEmpty {
            // Respeita o modo silencioso e não interrompe a música de quem está jogando.
            try? AVAudioSession.sharedInstance().setCategory(.ambient, options: .mixWithOthers)
        }
        if players[name] == nil, let url = Bundle.main.url(forResource: name, withExtension: "wav") {
            players[name] = try? AVAudioPlayer(contentsOf: url)
        }
        players[name]?.currentTime = 0
        players[name]?.play()
    }
}
