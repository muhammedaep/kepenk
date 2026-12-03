import Foundation

/// Arayüz dili. Türkçe ana dil; İngilizce Ayarlar'dan seçilir.
enum Lang: String, CaseIterable { case tr, en }

/// Kullanıcıya görünen bütün metinlerin anahtarları.
enum S: String, CaseIterable {
    // Menü
    case keepAwake, closeShutter, noteAndClose, settings, checkForUpdates, quit
    case statusTipOn, statusTipOff, statusAXOn, handleTip
    // Kilit
    case lockFailedTitle, lockFailedBody, lockFnMissing, lockNotShown
    // Not
    case noteTitle, cancel, noteHintMenu, noteHintOver, noteAttach, noteDrop, noteCounter
    // Ayarlar
    case settingsTitle, appearance, appearanceAX, lockOnClose, sleep, keepAwakeLong, awakeWhileClosed
    case idleClose, idleOff, idleMinutes, sound, showClock, showHandle, launchAtLogin
    case tryShutter, tryHint, loginFailTitle, loginFailBody, language, languageNote
    // Güncellemeler
    case updates, autoCheck, autoInstall, versionLabel, checkNow
    // Grafiti
    case graffitiEdit, graffitiSection, graffitiShow, graffitiEditButton, graffitiClearAll, graffitiClearConfirm
    case graffitiAdd, graffitiDelete, graffitiCancel, graffitiDone, graffitiSaveChanges, graffitiSave, graffitiDiscard
    case graffitiImportFailed, graffitiLimit, graffitiHint
    // Temalar
    case themeKrem, themeCelik, themeAntrasit
}

private let table: [S: (tr: String, en: String)] = [
    .keepAwake: ("Uyanık Tut", "Keep Awake"),
    .closeShutter: ("Kepengi İndir", "Lower Shutter"),
    .noteAndClose: ("Not Bırak ve İndir…", "Leave a Note and Lower…"),
    .settings: ("Ayarlar…", "Settings…"),
    .checkForUpdates: ("Güncellemeleri Denetle…", "Check for Updates…"),
    .quit: ("Kepenk'ten Çık", "Quit Kepenk"),
    .statusTipOn: ("Uyanık Tut açık — sol tık: kapat, sağ tık: menü", "Keep Awake is on — click: turn off, right-click: menu"),
    .statusTipOff: ("Sol tık: Uyanık Tut, sağ tık: menü", "Click: Keep Awake, right-click: menu"),
    .statusAXOn: ("Kepenk — Uyanık Tut açık", "Kepenk — Keep Awake on"),
    .handleTip: ("Aşağı çek: kepengi indir · İki parmakla çek: indir ve not yaz",
                 "Drag down: lower the shutter · Two-finger pull: lower and write a note"),

    .lockFailedTitle: ("Kepenk Mac'i kilitleyemedi", "Kepenk couldn't lock your Mac"),
    .lockFailedBody: ("Kepenk indi ama ekran kilitli değil.\n\n%@", "The shutter is down but the screen isn't locked.\n\n%@"),
    .lockFnMissing: ("Kilit işlevi bu macOS sürümünde bulunamadı.", "The lock function isn't available on this macOS version."),
    .lockNotShown: ("Kilit ekranı açılmadı.", "The lock screen didn't appear."),

    .noteTitle: ("Not Bırak", "Leave a Note"),
    .cancel: ("İptal", "Cancel"),
    .noteHintMenu: ("Kepenge bantlanacak notu yaz. Enter: kaydet · Shift+Enter: alt satır. Kepenk açılınca silinir.",
                    "Write the note to tape on the shutter. Enter: save · Shift+Enter: new line. Removed when the shutter opens."),
    .noteHintOver: ("Kepenge bantlanacak notu yaz. Enter: kaydet · Shift+Enter: alt satır.",
                    "Write the note to tape on the shutter. Enter: save · Shift+Enter: new line."),
    .noteAttach: ("Yapıştır", "Tape It"),
    .noteDrop: ("İndir ↓", "Lower ↓"),
    .noteCounter: ("%ld/%ld · %ld/%ld satır", "%ld/%ld · %ld/%ld lines"),

    .settingsTitle: ("Kepenk Ayarları", "Kepenk Settings"),
    .appearance: ("Görünüm", "Appearance"),
    .appearanceAX: ("Görünüm: %@", "Appearance: %@"),
    .lockOnClose: ("Kepenk inince Mac'i kilitle", "Lock the Mac when the shutter is down"),
    .sleep: ("Uyku", "Sleep"),
    .keepAwakeLong: ("Uyanık Tut (Mac uyumaz, ekran kararmaz)", "Keep Awake (no sleep, display stays on)"),
    .awakeWhileClosed: ("Kepenk inikken Mac uyumasın", "Don't sleep while the shutter is down"),
    .idleClose: ("Boşta kalınca indir", "Lower when idle"),
    .idleOff: ("Kapalı", "Off"),
    .idleMinutes: ("%ld dakika", "%ld min"),
    .sound: ("Ses", "Sound"),
    .showClock: ("Saati göster", "Show clock"),
    .showHandle: ("Üstteki tutamağı göster", "Show the handle at the top"),
    .launchAtLogin: ("Girişte başlat", "Open at login"),
    .tryShutter: ("Kepengi Dene", "Try the Shutter"),
    .tryHint: ("Deneme kilitlemez.", "Trying doesn't lock."),
    .loginFailTitle: ("Girişte başlatma ayarlanamadı", "Couldn't set Open at Login"),
    .loginFailBody: ("Uygulamayı /Applications klasörüne taşıyıp tekrar dene.\n\n%@",
                     "Move the app to /Applications and try again.\n\n%@"),
    .language: ("Dil", "Language"),
    .languageNote: ("Güncelleme pencereleri yeniden açılışta değişir.", "Update windows switch after relaunch."),

    .updates: ("Güncellemeler", "Updates"),
    .autoCheck: ("Güncellemeleri otomatik denetle", "Automatically check for updates"),
    .autoInstall: ("Güncellemeleri otomatik indir ve kur", "Automatically download and install updates"),
    .versionLabel: ("Sürüm %@ (%@)", "Version %@ (%@)"),
    .checkNow: ("Şimdi Kontrol Et", "Check Now"),

    .graffitiEdit: ("Grafiti Düzenle…", "Edit Graffiti…"),
    .graffitiSection: ("Grafiti", "Graffiti"),
    .graffitiShow: ("Grafitileri göster", "Show graffiti"),
    .graffitiEditButton: ("Düzenle…", "Edit…"),
    .graffitiClearAll: ("Tümünü Sil", "Remove All"),
    .graffitiClearConfirm: ("Bütün grafitiler silinsin mi?", "Remove all graffiti?"),
    .graffitiAdd: ("+ Ekle", "+ Add"),
    .graffitiDelete: ("Sil", "Delete"),
    .graffitiCancel: ("Vazgeç", "Cancel"),
    .graffitiDone: ("Bitti", "Done"),
    .graffitiSaveChanges: ("Değişiklikler kaydedilsin mi?", "Save your changes?"),
    .graffitiSave: ("Kaydet", "Save"),
    .graffitiDiscard: ("Kaydetme", "Don't Save"),
    .graffitiImportFailed: ("Şu dosyalar eklenemedi: %@", "These files couldn't be added: %@"),
    .graffitiLimit: ("En fazla %ld grafiti eklenebilir.", "You can add up to %ld pieces."),
    .graffitiHint: ("Sürükle: taşı · Köşe: büyüt · ⌥ köşe ya da iki parmak: döndür · ⌘Z: geri al",
                    "Drag: move · Corner: resize · ⌥ corner or two fingers: rotate · ⌘Z: undo"),

    .themeKrem: ("Krem", "Cream"),
    .themeCelik: ("Çelik", "Steel"),
    .themeAntrasit: ("Antrasit", "Anthracite"),
]

func tr(_ key: S, _ lang: Lang) -> String {
    guard let e = table[key] else { return key.rawValue }
    return lang == .tr ? e.tr : e.en
}

func dateLocale(_ lang: Lang) -> Locale { Locale(identifier: lang == .tr ? "tr_TR" : "en_US") }

/// Kepenkteki tarih satırı biçimi.
func dateFormat(_ lang: Lang) -> String { lang == .tr ? "d MMMM EEEE" : "EEEE, MMMM d" }

extension ThemeID {
    func name(_ lang: Lang) -> String {
        switch self {
        case .krem: return tr(.themeKrem, lang)
        case .celik: return tr(.themeCelik, lang)
        case .antrasit: return tr(.themeAntrasit, lang)
        }
    }
}
