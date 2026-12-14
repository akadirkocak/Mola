import AppKit

/// macOS sistem seslerini çalar.
enum SoundPlayer {
    private static var current: NSSound?

    static func play(_ name: String, volume: Float = 0.6) {
        guard let sound = NSSound(named: NSSound.Name(name))?.copy() as? NSSound else { return }
        sound.volume = volume
        current?.stop()
        current = sound
        sound.play()
    }
}
