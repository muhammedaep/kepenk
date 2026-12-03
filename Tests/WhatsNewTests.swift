import Foundation

func whatsNewTests() {
    // Sürüm karşılaştırma
    expect(compareVersions("1.0.0", "1.1.0") < 0, "1.0.0 < 1.1.0")
    expect(compareVersions("1.10.0", "1.9.2") > 0, "sayısal karşılaştırma")
    expect(compareVersions("1.1", "1.1.0") == 0, "eksik parça 0 sayılır")

    // Ne zaman gösterilir
    expect(!shouldShowWhatsNew(lastSeen: nil, current: "1.1.0", priorLaunch: false), "ilk kurulumda gösterilmez")
    expect(shouldShowWhatsNew(lastSeen: nil, current: "1.1.0", priorLaunch: true), "1.0.0'dan güncelleme → göster")
    expect(shouldShowWhatsNew(lastSeen: "1.0.0", current: "1.1.0", priorLaunch: true), "yeni sürüm → göster")
    expect(!shouldShowWhatsNew(lastSeen: "1.1.0", current: "1.1.0", priorLaunch: true), "aynı sürüm → bir kez")
    expect(!shouldShowWhatsNew(lastSeen: "1.2.0", current: "1.1.0", priorLaunch: true), "eski sürüme dönüş → gösterme")

    // CHANGELOG bölümü
    let md = """
    # Değişiklikler

    ## 1.1.0

    - Grafiti kolajı.
    - Saat kaldırıldı.

    ### English

    - Graffiti collage.
    - Clock removed.

    ## 1.0.0

    İlk açık sürüm.

    - Eski madde.
    """
    expect(changelogSection(md, version: "1.1.0", lang: .tr) == ["Grafiti kolajı.", "Saat kaldırıldı."], "Türkçe maddeler")
    expect(changelogSection(md, version: "1.1.0", lang: .en) == ["Graffiti collage.", "Clock removed."], "İngilizce maddeler")
    expect(changelogSection(md, version: "1.0.0", lang: .en) == ["Eski madde."], "İngilizcesi yoksa Türkçe")
    expect(changelogSection(md, version: "9.9.9", lang: .tr).isEmpty, "olmayan sürüm boş")
}
