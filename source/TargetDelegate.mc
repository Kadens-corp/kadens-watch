import Toybox.Lang;
import Toybox.WatchUi;

//! Les entrées de la montre pendant une séance.
//!
//! Sur la Vivoactive 5 : bouton haut = `onSelect` = valider, bouton bas =
//! `onBack` = quitter (comportement par défaut, gardé tel quel). L'écran
//! tactile, lui, ne fait **rien** : une manche ou une serviette qui frôle
//! l'écran pendant une série ne doit ni valider ni quitter l'appli.
class TargetDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onSelect() as Boolean {
        getApp().validate();
        return true;
    }

    //! Rendre `true` consomme le tap : il ne devient pas un `onSelect`.
    function onTap(clickEvent as WatchUi.ClickEvent) as Boolean {
        return true;
    }

    //! Un glissement vers la droite vaut « retour » sur écran tactile, donc
    //! quitter l'appli. On le consomme : on ne sort que par le bouton bas.
    function onSwipe(swipeEvent as WatchUi.SwipeEvent) as Boolean {
        return true;
    }
}
