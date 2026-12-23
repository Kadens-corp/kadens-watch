import Toybox.Lang;
import Toybox.System;
import Toybox.WatchUi;

//! Les entrées de la montre pendant une séance : **seuls les boutons valident**.
//!
//! Bouton haut (`KEY_ENTER`, START sur la Forerunner) = valider. Bouton bas
//! (`KEY_ESC`, BACK) = quitter, en passant par le menu de fin si une activité
//! s'enregistre. Le doigt ne fait que tourner les pages et, sur celle des reps,
//! toucher « - » et « + » : une manche qui frôle l'écran ne coche rien et ne
//! quitte rien.
//!
//! Le piège : un tap déclenche d'abord `onSelect`, et un glissement vers la
//! droite `onBack`, **avant** `onTap` et `onSwipe`. Agir dans ces deux-là, c'est
//! accepter le tactile. Ils rendent donc `false` pour laisser venir l'entrée
//! brute, la seule qui dise si c'est un bouton ou l'écran.
class TargetDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() as Boolean {
        return false;
    }

    function onBack() as Boolean {
        return false;
    }

    function onKey(keyEvent as WatchUi.KeyEvent) as Boolean {
        var app = getApp();
        var key = keyEvent.getKey();

        if (key == WatchUi.KEY_ENTER) {
            if (app.recording.isOpen() && (app.done || app.outcome != OUTCOME_NONE)) {
                pushEndMenu(true);
            } else {
                app.validate();
            }
            return true;
        }

        if (key == WatchUi.KEY_ESC && app.recording.isOpen()) {
            pushEndMenu(app.done);
            return true;
        }

        // Rien à enregistrer : le bouton bas quitte, comportement par défaut.
        return false;
    }

    function onNextPage() as Boolean {
        getApp().movePage(1);
        return true;
    }

    function onPreviousPage() as Boolean {
        getApp().movePage(-1);
        return true;
    }

    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        var app = getApp();
        if (app.page != PAGE_REPS) {
            return true;
        }
        var point = clickEvent.getCoordinates();
        var settings = System.getDeviceSettings();
        var x = point[0] * 100 / settings.screenWidth;
        var y = point[1] * 100 / settings.screenHeight;
        // Des zones plus larges que les ronds dessinés, pour un doigt moite.
        if (y > 30 && y < 70) {
            if (x < 35) {
                app.adjustReps(-1);
            } else if (x > 65) {
                app.adjustReps(1);
            }
        }
        return true;
    }

    function onHold(clickEvent as WatchUi.ClickEvent) as Boolean {
        return true;
    }

    function onSwipe(swipeEvent as WatchUi.SwipeEvent) as Boolean {
        return true;
    }
}
