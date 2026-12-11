import CoreGraphics
import XCTest

/// Interacts with the installed product, not a replacement lab UI. Seeded data is synthetic.
final class NavigationUITests: XCTestCase {
    private let app = XCUIApplication(bundleIdentifier: "app.monologue.mobile")

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
        app.launchArguments += ["-AppleLanguages", "(pt-BR)", "-AppleLocale", "pt_BR"]
        app.launch()
        XCTAssertTrue(hittable(element("compasso-tab-today")))
    }

    private func element(_ id: String) -> XCUIElement {
        app.descendants(matching: .any)[id].firstMatch
    }

    private func labelContaining(_ text: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
    }

    private func button(_ label: String) -> XCUIElement {
        app.buttons[label].firstMatch
    }

    private func hittable(_ item: XCUIElement, timeout: TimeInterval = 15) -> Bool {
        XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND hittable == true"), object: item)], timeout: timeout) == .completed
    }

    private func gone(_ item: XCUIElement) -> Bool {
        XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false OR hittable == false"), object: item)], timeout: 15) == .completed
    }

    private func absent(_ item: XCUIElement) -> Bool {
        XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: item)], timeout: 15) == .completed
    }

    private func buttonAny(_ labels: [String]) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
    }

    private func tap(_ item: XCUIElement) {
        XCTAssertTrue(hittable(item))
        item.tap()
    }

    private func tab(_ id: String) {
        let item = element("compasso-tab-\(id)")
        tap(item)
        XCTAssertTrue(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "selected == true"), object: item)], timeout: 15) == .completed)
    }

    private func openDrawer() {
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Abrir menu lateral")).firstMatch)
        XCTAssertTrue(element("compasso-drawer-close-surface").waitForExistence(timeout: 15))
    }

    private func closeDrawer() {
        XCTAssertTrue(element("compasso-drawer-close-surface").waitForExistence(timeout: 15))
        // The pushed stage extends off-screen; use the visible strip rather than its inaccessible center.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.50)).tap()
        XCTAssertTrue(absent(element("compasso-drawer-close-surface")))
    }

    private func openSearch() {
        tap(button("Buscar no diário"))
        XCTAssertTrue(hittable(element("Texto para buscar")))
    }

    private func closeSheet() {
        tap(buttonAny(["Fechar", "Close"]))
    }

    func testSearchKeyboardDismissal() {
        tab("today")
        let compose = element("Texto da entrada")
        if !compose.isHittable { tap(button("Expandir compositor")) }
        tap(compose)
        compose.typeText("QA rascunho")
        for _ in 0..<10 {
            openSearch()
            XCTAssertFalse(button("Favoritos").isHittable)
            tap(element("Texto para buscar"))
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 10))
            element("Texto para buscar").typeText("QA")
            tap(button("Fechar busca"))
            XCTAssertTrue(absent(app.keyboards.firstMatch))
            XCTAssertTrue(gone(element("Texto para buscar")))
            XCTAssertTrue(hittable(button("Buscar no diário")))
        }
        // A return to Today must not restore the search's keyboard.
        tab("pages")
        XCTAssertTrue(gone(element("Texto da entrada")))
        tab("today")
        XCTAssertTrue(absent(app.keyboards.firstMatch))
        if !compose.isHittable { tap(button("Expandir compositor")) }
        XCTAssertTrue(hittable(compose))
        XCTAssertTrue((compose.value as? String ?? "").contains("QA rascunho"))
    }

    func testDrawerAndTabOwnership() {
        for _ in 0..<2 {
            for name in ["today", "pages", "letters", "tags"] {
                tab(name)
                openDrawer()
                XCTAssertFalse(element("Texto da entrada").isHittable)
                XCTAssertFalse(button("Escrever uma carta").isHittable)
                closeDrawer()
                let left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.014, dy: 0.55))
                let right = app.coordinate(withNormalizedOffset: CGVector(dx: 0.82, dy: 0.55))
                left.press(forDuration: 0.08, thenDragTo: right)
                XCTAssertTrue(element("compasso-drawer-close-surface").waitForExistence(timeout: 15))
                let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.94, dy: 0.55))
                let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.18, dy: 0.55))
                start.press(forDuration: 0.08, thenDragTo: end)
                XCTAssertTrue(absent(element("compasso-drawer-close-surface")))
                XCTAssertTrue(hittable(element("compasso-tab-\(name)")))
            }
        }
    }

    func testDedicatedCollectionsAndExactDay() {
        tab("letters")
        openDrawer()
        tap(button("Favoritos"))
        XCTAssertTrue(app.navigationBars["Favoritos"].waitForExistence(timeout: 15))
        let favorite = labelContaining("QA favorito sintético")
        XCTAssertTrue(hittable(favorite))
        XCTAssertFalse(labelContaining("QA fixada sintética").isHittable)
        favorite.tap()
        XCTAssertTrue(absent(app.navigationBars["Favoritos"]))
        XCTAssertTrue(absent(element("compasso-drawer-close-surface")))
        XCTAssertTrue(labelContaining("QA favorito sintético").waitForExistence(timeout: 15))
        openDrawer()
        tap(button("Fixadas"))
        XCTAssertTrue(app.navigationBars["Fixadas"].waitForExistence(timeout: 15))
        XCTAssertTrue(hittable(labelContaining("QA fixada sintética")))
        XCTAssertFalse(labelContaining("QA favorito sintético").isHittable)
        closeSheet()
        closeDrawer()
    }

    func testLetterSearchReaderAndContacts() {
        tab("today")
        openSearch()
        tap(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Filtrar")).firstMatch)
        tap(button("Cartas"))
        let list = element("compasso-search-letters")
        XCTAssertTrue(list.waitForExistence(timeout: 15))
        let target = labelContaining("QA carta recebida dois")
        tap(target)
        XCTAssertTrue(element("compasso-letter-reader").waitForExistence(timeout: 15))
        XCTAssertTrue(labelContaining("QA carta recebida dois").waitForExistence(timeout: 15))
        XCTAssertTrue(button("Responder").exists)
        XCTAssertTrue(button("Guardar").exists)
        tap(button("Contatos, convites e perfil"))
        XCTAssertTrue(app.navigationBars["Contatos"].waitForExistence(timeout: 15))
        XCTAssertTrue(labelContaining("Contato QA").exists)
        XCTAssertTrue(button("Avisar quando chegar carta").exists)
        XCTAssertTrue(button("Convidar alguém").exists)
        XCTAssertFalse(button("Caixa").isHittable)
        XCTAssertFalse(button("Enviadas").isHittable)
        closeSheet()
        tap(button("Voltar"))
        let more = button("Mais opções de Cartas")
        let contacts = button("Contatos, convites e perfil")
        XCTAssertTrue(hittable(more))
        XCTAssertTrue(hittable(contacts))
        XCTAssertGreaterThanOrEqual(more.frame.width, 40)
        XCTAssertGreaterThanOrEqual(contacts.frame.width, 40)
        XCTAssertLessThanOrEqual(abs(more.frame.maxX - contacts.frame.minX), 3)
        more.tap()
        XCTAssertTrue(button("Marcar todas como lidas").waitForExistence(timeout: 10))
        XCTAssertFalse(button("Contatos").isHittable)
    }

    private func editorHex() -> String {
        let code = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "#[0-9A-Fa-f]{6}")).firstMatch
        XCTAssertTrue(code.waitForExistence(timeout: 10))
        return code.label.uppercased()
    }

    private func openColorEditor() {
        openDrawer()
        tap(button("Personalizar"))
        tap(button("Outra cor"))
        XCTAssertTrue(hittable(element("compasso-custom-color-apply")))
    }

    private func dismissSystemPicker() {
        let close = buttonAny(["Fechar", "Close"])
        if close.exists && close.isHittable {
            close.tap()
        } else {
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.09))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.50, dy: 0.85))
            start.press(forDuration: 0.08, thenDragTo: end)
        }
        XCTAssertTrue(hittable(element("compasso-custom-color-apply")))
    }

    func testCustomColorApplyCancelAndRelaunch() {
        openColorEditor()
        let before = editorHex()
        tap(element("compasso-custom-color-picker"))
        tap(app.descendants(matching: .any).matching(NSPredicate(format: "label IN %@", ["Grade", "Grid"])).firstMatch)
        // Public system picker on a portrait simulator: choose a swatch inside the grid.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.28, dy: 0.43)).tap()
        dismissSystemPicker()
        let chosen = editorHex()
        XCTAssertNotEqual(before, chosen)
        tap(element("compasso-custom-color-apply"))
        tap(button("Outra cor"))
        XCTAssertEqual(editorHex(), chosen)
        tap(element("compasso-custom-color-cancel"))
        app.terminate()
        app.launch()
        XCTAssertTrue(hittable(element("compasso-tab-today")))
        openColorEditor()
        XCTAssertEqual(editorHex(), chosen)
        tap(element("compasso-custom-color-cancel"))
    }
}
