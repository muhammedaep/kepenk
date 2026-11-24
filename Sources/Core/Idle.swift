import Foundation

/// Boşta kalma süresi dolunca kepenk inmeli mi? İnen kepenk Mac'i kilitlediği için şu durumlarda inmez:
/// video/görüşme ekran uykusunu engelliyor, Uyanık Tut açık (Caffeine gibi), ekran zaten kilitli,
/// ya da oturum arka planda (hızlı kullanıcı değiştirme). Assertion sorgusu pahalı: yalnızca eşik geçince yapılır.
func shouldIdleClose(idleSeconds: Double, minutes: Int, phase: ShutterPhase,
                     displaySleepPrevented: () -> Bool, keepAwake: Bool,
                     screenLocked: Bool, onConsole: Bool) -> Bool {
    guard minutes > 0, phase == .open, !keepAwake, !screenLocked, onConsole,
          idleSeconds >= Double(minutes * 60) else { return false }
    return !displaySleepPrevented()
}
