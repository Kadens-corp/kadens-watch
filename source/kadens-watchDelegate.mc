import Toybox.Lang;
import Toybox.WatchUi;

class kadens_watchDelegate extends WatchUi.BehaviorDelegate {

    function initialize() {
        BehaviorDelegate.initialize();
    }

    function onMenu() as Boolean {
        WatchUi.pushView(new Rez.Menus.MainMenu(), new kadens_watchMenuDelegate(), WatchUi.SLIDE_UP);
        return true;
    }

}